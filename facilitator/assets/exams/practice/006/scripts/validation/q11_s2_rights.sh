#!/bin/bash
# It has the one right it needs, and only root and status can start it

expected=$(cat /opt/practice/program.sha256)
docker exec -i server01 bash -s "$expected" <<'EOF'
[ "$(sha256sum /usr/local/bin/status-page)" = "$1" ] || { echo "The program was changed"; exit 1; }
[ "$(getcap /usr/local/bin/status-page)" = '/usr/local/bin/status-page cap_net_bind_service=ep' ] \
  || [ "$(getcap /usr/local/bin/status-page)" = '/usr/local/bin/status-page cap_net_bind_service=eip' ] || { echo "The rights are: $(getcap /usr/local/bin/status-page)"; exit 1; }
[ -z "$(find /usr/local/bin/status-page -perm /6000)" ] || { echo "The program runs as its owner"; exit 1; }
[ "$(cat /proc/sys/net/ipv4/ip_unprivileged_port_start)" = 1024 ] || { echo "All programs may use low ports now"; exit 1; }
[ "$(stat -c %U /usr/local/bin/status-page)" = root ] || { echo "The program does not belong to root"; exit 1; }
sudo -u status test -w /usr/local/bin/status-page && { echo "status can change the program"; exit 1; }
for user in nobody www-data; do sudo -u $user test -x /usr/local/bin/status-page && { echo "$user can start the program"; exit 1; }; done
sudo -u status test -x /usr/local/bin/status-page || { echo "status cannot start the program"; exit 1; }
EOF
