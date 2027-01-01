#!/bin/bash
# A second run changes nothing

. "$(dirname "$0")/project.sh"
play_ok users.yml
play_ok users.yml
grep -qE '^web1 .*ok=[1-9]' "$log" && grep -qE '^web2 .*ok=[1-9]' "$log" || { echo "The playbook does not run on web1 and web2"; exit 1; }
unchanged
