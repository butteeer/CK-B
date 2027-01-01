#!/bin/bash
# play OPTIONS...: run a playbook of the project. The output is in $log, and the result in $status.

cd /tmp/exam/ansible || exit 1
export ANSIBLE_NOCOLOR=1 ANSIBLE_HOST_KEY_CHECKING=False ANSIBLE_PIPELINING=True
log=$(mktemp)
trap 'rm -f "$log"' EXIT
play() { timeout 100 ansible-playbook "$@" > "$log" 2>&1 < /dev/null; status=$?; }
play_ok() { play "$@"; [ $status = 0 ] || { echo "ansible-playbook $* fails:"; grep -iE 'fatal|error' "$log" | head -3 | cut -c1-300; exit 1; }; }
unchanged() { ! grep -qE 'changed=[1-9]' "$log" || { echo "ansible-playbook changes something again:"; grep -B 30 'PLAY RECAP' "$log" | grep '^changed' | head -3; exit 1; }; }
