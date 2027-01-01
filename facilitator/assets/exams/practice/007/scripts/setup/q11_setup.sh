#!/bin/bash
# Question 11: Update servers one after the other

. "$(dirname "$0")/project.sh"
printf '%s\n' '[web]' web1 web2 web3 > hosts
cat > update.yml <<'EOF'
- name: Update the shop
  hosts: web
  become: true
  gather_facts: false
  tasks:
    - name: Install the new version
      ansible.builtin.command: shop-update {{ version }}
EOF
servers web1 web2 web3
for server in web1 web2 web3; do
  docker exec -i "$server" bash -s <<'EOF'
echo 1.0 > /var/www/html/version
echo 'server { listen 80; root /var/www/html; }' > /etc/nginx/sites-available/default
nginx
cat > /usr/local/bin/shop-update <<'PROGRAM'
#!/bin/bash
# Installs a version. The shop is not available until it has started again in the background.
[ -n "$1" ] || { echo "Usage: shop-update VERSION"; exit 1; }
echo "$(date +%s%N) stop" >> /var/log/shop-update.log
rm -f /var/www/html/version
echo "Installing version $1. The shop starts in the background."
setsid bash -c "sleep 1; [ -e /etc/shop-broken ] || { echo '$1' > /var/www/html/version; echo \"\$(date +%s%N) ready\" >> /var/log/shop-update.log; }" > /dev/null 2>&1 < /dev/null &
PROGRAM
chmod 755 /usr/local/bin/shop-update
EOF
done
