#!/bin/bash
# Nothing changes if both are run again

. "$(dirname "$0")/cloud.sh"
tofu plan -no-color -detailed-exitcode > "$log" 2>&1 || fail "tofu plan still wants to change something: $(grep -m1 -E '^Plan|Error' "$log")"
play
for server in shop-1 shop-2; do grep -qE "^$server .*ok=[1-9]" "$log" || fail "The playbook does not run on $server"; done
! grep -qE 'changed=[1-9]' "$log" || fail "The playbook changes something again: $(grep -m1 '^changed' "$log")"
