#!/bin/bash
# Question 10: Go back after a failed update

. "$(dirname "$0")/project.sh"
printf '%s\n' '[web]' web1 > hosts
cat > deploy.yml <<'EOF'
- name: Install a version of the shop
  hosts: web
  become: true
  tasks:
    - name: Use the version
      ansible.builtin.file:
        src: /srv/shop/releases/{{ version }}
        dest: /srv/shop/current
        state: link

    - name: Ask the shop if it works
      ansible.builtin.uri:
        url: http://localhost/health
EOF
servers web1
docker exec -i web1 bash -s <<'EOF'
for version in 1.0 2.0 2.1 3.0; do
  mkdir -p /srv/shop/releases/$version
  echo "Shop $version" > /srv/shop/releases/$version/index.html
  echo ok > /srv/shop/releases/$version/health
done
# These two do not work
rm /srv/shop/releases/2.0/health /srv/shop/releases/3.0/health
ln -s /srv/shop/releases/1.0 /srv/shop/current
echo 'server { listen 80; root /srv/shop/current; }' > /etc/nginx/sites-available/default
nginx
EOF
