#!/bin/bash
# virtual-machines.sh
#
# The three virtual machines of questions that need real nodes. They run in the container
# vm-cluster, this script controls them and connects this machine to them.
#
# Usage:
#   virtual-machines start <state>
#       Starts the machines, or resets the running ones. The states are in vm-cluster/vmctl.py.
#       Prints the steps for the facilitator, and "PROBLEM <text>" when the user can do something.
#   virtual-machines stop
#       Turns them off and removes the connection

SERVICE=http://vm-cluster:8080
NETWORK=10.10.0.0/24
NODES=(cp1:10.10.0.10 worker1:10.10.0.11 worker2:10.10.0.12)
SSH_CONFIG=/etc/ssh/ssh_config.d/practice.conf
KUBECONFIG_FILE=/home/candidate/.kube/kubeconfig

log() {
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" >&2
}

# Docker mounts this file, so it can be changed but not replaced
forget_names() {
  local others
  others=$(grep -v '# virtual machine$' /etc/hosts)
  echo "$others" > /etc/hosts
}

connect() {
  local gateway node
  gateway=$(getent ahostsv4 vm-cluster | awk 'NR == 1 {print $1}')
  ip route replace "$NETWORK" via "$gateway" || return 1

  forget_names
  for node in "${NODES[@]}" cluster-endpoint:10.10.0.10; do
    echo "${node#*:} ${node%%:*} # virtual machine"
  done >> /etc/hosts

  # The same start as in practice-machines, which can add its servers to this file.
  # The host keys change whenever the machines are made again.
  {
    printf '%s\n' 'Host *' '  StrictHostKeyChecking no' '  UserKnownHostsFile /dev/null' '  LogLevel ERROR'
    for node in "${NODES[@]}"; do
      printf '%s\n' "Host ${node%%:*}" '  User candidate'
    done
  } > "$SSH_CONFIG"

  # Connections to the cluster before this one
  rm -f "$KUBECONFIG_FILE"
  [ "$1" = empty ] && return 0
  (umask 077; curl -sf "$SERVICE/kubeconfig" > "$KUBECONFIG_FILE") || return 1
  kubectl --kubeconfig "$KUBECONFIG_FILE" --request-timeout=20s get --raw /readyz > /dev/null
}

start() {
  local state=$1 line last=''
  while read -r line; do
    case $line in
      STEP*) echo "$line" ;;
      *) last=$line ;;
    esac
  done < <(curl -sN -X POST "$SERVICE/start?state=$state")

  if [ "$last" != OK ]; then
    log "ERROR: The virtual machines did not start: ${last:-no answer}"
    [ -n "$last" ] && echo "PROBLEM ${last#ERROR }"
    return 1
  fi
  if ! connect "$state"; then
    log "ERROR: The virtual machines run, but this machine cannot reach them"
    return 1
  fi
}

stop() {
  # The service is missing on computers that only use containers
  curl -s --connect-timeout 3 -X POST "$SERVICE/stop" > /dev/null
  forget_names
  ip route del "$NETWORK" 2> /dev/null
  return 0
}

case $1 in
  start) start "${2:-ready}" ;;
  stop) stop ;;
  *) echo "Usage: virtual-machines start <state> | stop"; exit 2 ;;
esac
