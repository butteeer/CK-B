#!/bin/bash
# Question 2: Encrypt passwords with Ansible Vault

. "$(dirname "$0")/project.sh"
echo 'localhost ansible_connection=local' > hosts
mkdir -p group_vars/all
printf '%s\n' 'db_host: db.shop.example' 'db_user: shop' > group_vars/all/settings.yml
printf '%s\n' 'db_password: Tulip-and-River-9' 'mail_password: Seven-Lamps-4' > group_vars/all/secrets.yml
cat > deploy.yml <<'EOF'
- name: Write the settings of the shop
  hosts: localhost
  gather_facts: false
  tasks:
    - name: Create the folder
      ansible.builtin.file:
        path: /tmp/exam/shop
        state: directory
        mode: "0700"
    - name: Write the file
      ansible.builtin.copy:
        dest: /tmp/exam/shop/shop.conf
        content: "{{ db_user }}:{{ db_password }}@{{ db_host }} mail:{{ mail_password }}\n"
        mode: "0600"
EOF
echo 'practice-vault-key-58' > /tmp/exam/vault-password
chmod 600 /tmp/exam/vault-password
