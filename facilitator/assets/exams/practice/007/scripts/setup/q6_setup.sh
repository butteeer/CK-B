#!/bin/bash
# Question 6: Find out why a variable is wrong

. "$(dirname "$0")/project.sh"
cat > hosts <<'EOF'
[web]
web1
web2

[test]
test1

[all:vars]
ansible_connection=local
EOF
mkdir -p group_vars host_vars roles/limits/{tasks,vars}
echo 'max_clients: 100' > group_vars/all.yml
echo 'max_clients: 500' > group_vars/webserver.yml
echo 'max_clients: 200' > host_vars/web2.yml
echo 'max_clients: 50' > roles/limits/vars/main.yml
cat > roles/limits/tasks/main.yml <<'EOF'
- name: Create the folder
  ansible.builtin.file:
    path: /tmp/exam/limits
    state: directory
    mode: "0755"

- name: Write the limit
  ansible.builtin.copy:
    dest: /tmp/exam/limits/{{ inventory_hostname }}.conf
    content: "max_clients={{ max_clients }}\n"
    mode: "0644"
EOF
cat > site.yml <<'EOF'
- name: Set the limits
  hosts: all
  gather_facts: false
  roles:
    - limits
EOF
