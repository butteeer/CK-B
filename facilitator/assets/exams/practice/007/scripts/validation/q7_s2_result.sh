#!/bin/bash
# On a fresh server, the playbook does all of the work

. "$(dirname "$0")/project.sh"
docker exec web1 bash -c 'rm -rf /srv/shop /etc/profile.d/shop.sh; userdel shop' > /dev/null 2>&1
play_ok setup.yml
play_ok setup.yml
docker exec -i web1 bash -s <<'EOF'
[ "$(getent passwd shop | cut -d: -f6,7)" = /srv/shop:/usr/sbin/nologin ] || { echo "The user shop is not right"; exit 1; }
[ "$(stat -c '%U %G %a' /srv/shop)" = 'shop shop 750' ] || { echo "The folder is not right"; exit 1; }
[ "$(cat /etc/profile.d/shop.sh | grep -c 'export SHOP_HOME=/srv/shop$')" = 1 ] || { echo "The variable must be set exactly once"; exit 1; }
grep -q blue /srv/shop/theme/colors.css || { echo "The theme is missing"; exit 1; }
grep -qx 'Shop 4.2' /srv/shop/info.txt || { echo "The version is missing in info.txt"; exit 1; }
EOF
