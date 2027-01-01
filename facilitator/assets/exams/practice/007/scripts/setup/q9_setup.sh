#!/bin/bash
# Question 9: Turn a playbook into a role

. "$(dirname "$0")/project.sh"
printf '%s\n' '[web]' web1 > hosts
mkdir -p templates
cat > templates/site.conf.j2 <<'EOF'
server {
    listen {{ website_port }};
    default_type text/plain;
    location / { return 200 "{{ website_name }} ({{ website_env }})\n"; }
}
EOF
cat > site.yml <<'EOF'
- name: Set up the website
  hosts: web
  become: true
  vars:
    website_name: Flower shop
    website_port: 8080
    website_env: prod
  tasks:
    - name: Write the configuration
      ansible.builtin.template:
        src: site.conf.j2
        dest: /etc/nginx/sites-available/default
        mode: "0644"
      notify: Reload nginx

    - name: Start nginx
      ansible.builtin.service:
        name: nginx
        state: started

  handlers:
    - name: Reload nginx
      ansible.builtin.service:
        name: nginx
        state: reloaded
EOF
servers web1
