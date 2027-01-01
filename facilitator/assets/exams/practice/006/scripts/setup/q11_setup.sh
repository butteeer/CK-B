#!/bin/bash
# Question 11: Use port 443 without root

practice-machines start server01 --sysctl net.ipv4.ip_unprivileged_port_start=1024
docker exec -i server01 bash -s <<'EOF'
useradd -r -s /usr/sbin/nologin status
install -m 755 /usr/local/share/practice/status-page /usr/local/bin/status-page
EOF
mkdir -p /opt/practice
docker exec server01 sha256sum /usr/local/bin/status-page > /opt/practice/program.sha256
