#!/bin/bash
# pages NUMBER: exactly these servers exist, and each one has its own page

cd /tmp/exam/cloud || exit 1
unset "${!TF_VAR_@}" TF_WORKSPACE
export TF_CLI_CONFIG_FILE=/home/candidate/.tofurc TF_IN_AUTOMATION=1 TF_INPUT=0 ANSIBLE_NOCOLOR=1 ANSIBLE_HOST_KEY_CHECKING=False
log=$(mktemp)
trap 'rm -f "$log"' EXIT
fail() { echo "$*"; exit 1; }
apply() { tofu apply -auto-approve -no-color "$@" > "$log" 2>&1 || fail "tofu apply fails: $(grep -m1 Error "$log")"; }
play() { timeout 100 ansible-playbook site.yml > "$log" 2>&1 < /dev/null || fail "The playbook fails: $(grep -m1 -iE 'fatal|error' "$log" | cut -c1-300)"; }
pages() {
  local number found expected
  expected=$(seq -f 'shop-%.0f' "$1" | tr '\n' ' ')
  found=$(docker ps --format '{{.Names}}' --filter name=^shop- | sort -V | tr '\n' ' ')
  [ "$found" = "$expected" ] || fail "These servers are running: $found"
  for number in $(seq "$1"); do
    found=$(curl -s --max-time 3 "http://$(docker inspect -f '{{.NetworkSettings.Networks.bridge.IPAddress}}' "shop-$number")/")
    [ "$found" = "Hello from shop-$number" ] || fail "shop-$number answers: $(head -c 100 <<< "$found")"
  done
}
