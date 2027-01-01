#!/bin/bash
# Question 9: Find out why a program stops

practice-machines start server01
docker exec -i server01 bash -s <<'EOF'
useradd -r -s /usr/sbin/nologin stock
install -m 755 /usr/local/share/practice/stock-sync /usr/local/bin/stock-sync
mkdir -p /etc/stock-sync /var/lib/stock-sync
printf '%s\n' 'warehouse=Hamburg' 'password=practice-only' > /etc/stock-sync/main.conf
chmod 600 /etc/stock-sync/main.conf
EOF
# For the check. The originals must not be lying around on the server.
mkdir -p /opt/practice
docker exec server01 sha256sum /usr/local/bin/stock-sync > /opt/practice/program.sha256
docker exec server01 rm -rf /usr/local/share/practice
