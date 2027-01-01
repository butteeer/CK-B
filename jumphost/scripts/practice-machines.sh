#!/bin/bash
# practice-machines.sh
#
# Machines for the questions about Linux and networking.
#
# Usage:
#   practice-machines start <name> [options of docker run]
#       Starts a server with its own users and files. "ssh <name>" logs in as
#       admin, who may use sudo.
#   practice-machines image
#       Only makes the image of these servers available, as "practice-server"
#   practice-machines remove
#       Removes what these questions leave on this machine: simulated networks,
#       SSH settings and keys, and programs started from /opt/practice.
#       The servers are Docker containers, which the callers remove anyway.

IMAGE=practice-server
ARCHIVE=/usr/local/share/practice-server.tar.gz
SSH_CONFIG=/etc/ssh/ssh_config.d/practice.conf
KEY=/home/candidate/.ssh/id_ed25519

# The cleanup of a session also deletes all images. Several servers can start at the same time.
image() {
  (
    flock 9
    docker image inspect "$IMAGE" > /dev/null 2>&1 \
      || docker import --change 'CMD ["/usr/local/sbin/start-server"]' "$ARCHIVE" "$IMAGE" > /dev/null
  ) 9> /run/practice-machines.lock
}

start() {
  local name=$1
  shift

  image || return 1
  # Without this right, root cannot look into the programs of other users
  docker run -d --init --cap-add SYS_PTRACE --name "$name" --hostname "$name" "$@" "$IMAGE" > /dev/null || return 1

  mkdir -p -m 700 "$(dirname "$KEY")"
  [ -f "$KEY" ] || ssh-keygen -q -t ed25519 -N '' -C practice -f "$KEY"
  docker exec -i "$name" install -D -m 600 -o admin -g admin /dev/stdin /home/admin/.ssh/authorized_keys < "$KEY.pub"
  docker exec "$name" chown admin: /home/admin/.ssh

  # The servers are new for every question, so their host keys always change
  [ -f "$SSH_CONFIG" ] || printf '%s\n' 'Host *' '  StrictHostKeyChecking no' '  UserKnownHostsFile /dev/null' '  LogLevel ERROR' > "$SSH_CONFIG"
  local address
  address=$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}} {{end}}' "$name" | cut -d' ' -f1)
  printf '%s\n' "Host $name" "  HostName $address" '  User admin' >> "$SSH_CONFIG"

  for _ in $(seq 50); do
    docker exec "$name" ss -ltn 2> /dev/null | grep -q ':22 ' && return 0
    sleep 0.2
  done
  echo "ERROR: $name does not accept SSH connections"
  return 1
}

remove() {
  pkill -f /opt/practice/
  # Connections and tunnels to servers that are removed
  pkill -x ssh
  for network in $(ip netns list | cut -d' ' -f1); do
    ip netns pids "$network" | xargs -r kill -KILL
    ip netns delete "$network"
  done
  rm -rf /opt/practice /etc/netns "$SSH_CONFIG" /home/candidate/.ssh
}

case $1 in
  start) shift; start "$@" ;;
  image) image ;;
  remove) remove ;;
  *) echo "Usage: practice-machines start <name> [options of docker run] | image | remove"; exit 2 ;;
esac
