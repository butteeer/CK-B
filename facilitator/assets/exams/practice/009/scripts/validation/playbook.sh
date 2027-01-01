#!/bin/bash
# play: run the playbook ssh.yml. The output is in $log.

cd /tmp/exam/ssh || exit 1
export ANSIBLE_NOCOLOR=1 ANSIBLE_HOST_KEY_CHECKING=False ANSIBLE_PIPELINING=True
log=$(mktemp)
trap 'rm -f "$log"' EXIT
fail() { echo "$*"; exit 1; }
play() { timeout 100 ansible-playbook ssh.yml > "$log" 2>&1 < /dev/null || fail "The playbook fails: $(grep -m1 -iE 'fatal|error' "$log" | cut -c1-300)"; }
