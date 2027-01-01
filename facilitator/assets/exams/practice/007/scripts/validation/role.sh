#!/bin/bash
# use_role VARIABLES...: a small playbook that only uses the role

. "$(dirname "$0")/project.sh"
test_play=/tmp/exam/ansible/.check-role.yml
trap 'rm -f "$log" "$test_play"' EXIT
use_role() {
  local variable
  {
    printf '%s\n' '- hosts: web' '  become: true' '  roles:' '    - role: website'
    [ $# = 0 ] || echo '      vars:'
    for variable in "$@"; do echo "        $variable"; done
  } > "$test_play"
  play "$test_play"
}
answer() { sleep 0.5; docker exec web1 curl -s --max-time 3 "http://localhost:$1"; }
