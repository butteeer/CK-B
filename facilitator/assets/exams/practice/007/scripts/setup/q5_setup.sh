#!/bin/bash
# Question 5: Reload only after a change

. "$(dirname "$0")/project.sh"
printf '%s\n' '[web]' web1 > hosts
mkdir -p templates group_vars
printf '%s\n' 'greeting: Welcome' 'cache_time: 60' > group_vars/web.yml
echo 'server { listen 80 default_server; default_type text/plain; location / { return 200 "{{ greeting }}\n"; } }' > templates/site.conf.j2
echo 'add_header Cache-Control "max-age={{ cache_time }}";' > templates/cache.conf.j2
cat > site.yml <<'EOF'
- name: Configure the web server
  hosts: web
  become: true
  tasks:
    - name: Write the website
      ansible.builtin.template:
        src: site.conf.j2
        dest: /etc/nginx/sites-available/default
        mode: "0644"

    - name: Write the cache settings
      ansible.builtin.template:
        src: cache.conf.j2
        dest: /etc/nginx/conf.d/cache.conf
        mode: "0644"

    - name: Start nginx again
      ansible.builtin.shell: nginx -s stop; sleep 1; nginx
EOF
servers web1
docker exec web1 bash -c 'sed -i "1i error_log /var/log/nginx/error.log notice;" /etc/nginx/nginx.conf; nginx'
