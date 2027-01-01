#!/bin/bash
# The playbook works with any other list

. "$(dirname "$0")/people.sh"
list=$(mktemp); trap 'rm -f "$log" "$list"; timeout 60 ansible-playbook team.yml > /dev/null 2>&1; docker exec web1 bash -c "userdel -r omar; groupdel sales" > /dev/null 2>&1' EXIT
cat > "$list" <<'EOF'
people:
  - {name: omar, active: true, groups: [sales, release]}
  - {name: amira, active: false, groups: [design]}
  - {name: jonas, active: true, groups: [design]}
  - {name: nobody-knows, active: false, groups: []}
EOF
play_ok team.yml -e "@$list"
person omar /bin/bash release sales
person jonas /bin/bash design
gone amira
