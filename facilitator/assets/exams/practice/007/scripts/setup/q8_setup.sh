#!/bin/bash
# Question 8: Loop over a list of people

. "$(dirname "$0")/project.sh"
printf '%s\n' '[web]' web1 > hosts
cat > people.yml <<'EOF'
people:
  - name: amira
    active: true
    groups: [design, release]
  - name: jonas
    active: true
    groups: [release]
    shell: /bin/sh
  - name: lena
    active: false
    groups: [design]
  - name: mia
    active: true
    groups: []
EOF
servers web1
docker exec web1 bash -c 'useradd -m -s /bin/bash lena; groupadd finance; useradd -m -s /bin/bash -G finance jonas'
