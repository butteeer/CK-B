# Shared by all scripts of this set. They load it with: . "$(dirname "$0")/../vm.sh"

# on NODE: runs the script from standard input as root on a node
on() {
  timeout "${LIMIT:-60}" ssh -q -o BatchMode=yes -o ConnectTimeout=5 -o StrictHostKeyChecking=no \
    -o UserKnownHostsFile=/dev/null "candidate@$1" sudo bash -s
}

# Without a limit, kubectl waits forever for an API server that does not answer
k() { timeout 30 kubectl --request-timeout=10s "$@"; }

# within SECONDS COMMAND...: repeats a command until it works
within() {
  local end=$((SECONDS + $1))
  shift
  until "$@" > /dev/null 2>&1; do
    [ "$SECONDS" -lt "$end" ] || return 1
    sleep 2
  done
}

# has FILTER: the JSON from standard input meets the condition. jq 1.6 on the jumphost also
# reports success when there is no input at all, so never use jq -e without this.
has() {
  local input
  input=$(cat)
  [ -n "${input//[[:space:]]/}" ] && jq -e "$1" <<< "$input" > /dev/null
}

# pods_of NAMESPACE APP: the names of the running Pods of an application. It fails if there are none.
pods_of() {
  local names
  names=$(k get pods -n "$1" -l "app=$2" -o json \
    | jq -r '.items[] | select(.metadata.deletionTimestamp == null and .status.phase == "Running") | .metadata.name')
  [ -n "$names" ] && echo "$names"
}

node_state() { k get node "$1" -o jsonpath='{.status.conditions[?(@.type=="Ready")].status}'; }
ready() { [ "$(node_state "$1")" = True ]; }
# The API server has to answer. A node that was silent for too long has the state Unknown.
not_ready() { [[ "$(node_state "$1")" =~ ^(False|Unknown)$ ]]; }

# A node still counts as ready for about a minute after its kubelet has stopped. Without
# the wait, an unsolved question would get points.
broken() {
  within 150 not_ready "$1" && return
  echo "ERROR: $1 is still ready, the question could not be prepared"
  exit 1
}

# test_pod NODE: starts a new Pod on a node. Its name is in $pod, and it is removed at the end.
test_pod() {
  pod=check-$RANDOM$RANDOM
  trap 'k delete pod "$pod" -n default --force --grace-period=0 > /dev/null 2>&1' EXIT
  k run "$pod" -n default --image=busybox:1.36 --restart=Never \
    --overrides='{"spec": {"nodeName": "'"$1"'"}}' -- sleep 600 > /dev/null || return 1
  timeout 90 kubectl wait -n default --for=condition=Ready "pod/$pod" --timeout=80s > /dev/null
}

# download URL SHA256: keeps the file on this machine for the next time, and prints its path
download() {
  local file=/var/cache/vm-questions/$2
  mkdir -p /var/cache/vm-questions
  if ! sha256sum --quiet -c <<< "$2  $file" > /dev/null 2>&1; then
    curl -sfL --retry 2 --max-time 240 -o "$file" "$1" && sha256sum --quiet -c <<< "$2  $file" >&2 || return 1
  fi
  echo "$file"
}

# send FILE NODE PATH: copies a file to a node
send() {
  timeout 120 ssh -q -o BatchMode=yes -o ConnectTimeout=5 -o StrictHostKeyChecking=no \
    -o UserKnownHostsFile=/dev/null "candidate@$2" "sudo tee '$3' > /dev/null" < "$1"
}
