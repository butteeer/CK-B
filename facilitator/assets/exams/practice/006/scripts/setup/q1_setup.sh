#!/bin/bash
# Question 1: Turn off root and password login

practice-machines start server01
docker exec -i server01 bash -s <<'EOF'
useradd -m -s /bin/bash lena
echo 'lena:Winter-2026' | chpasswd
cat > /etc/ssh/sshd_config.d/10-installer.conf <<'CONF'
# Written by the installer
PermitRootLogin yes
PasswordAuthentication yes
KbdInteractiveAuthentication yes
CONF
install -D -m 600 /home/admin/.ssh/authorized_keys /root/.ssh/authorized_keys
kill -HUP "$(cat /run/sshd.pid)"
# It is closed for a moment while it starts again
sleep 0.5; for _ in $(seq 50); do ss -ltn | grep -q ':22 ' && break; sleep 0.1; done
EOF
