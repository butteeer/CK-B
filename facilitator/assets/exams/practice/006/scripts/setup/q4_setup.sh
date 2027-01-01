#!/bin/bash
# Question 4: Lock an account after wrong passwords

practice-machines start server01
docker exec -i server01 bash -s <<'EOF'
useradd -m -s /bin/bash mia
echo 'mia:Correct-Horse-7' | chpasswd
echo 'PasswordAuthentication yes' > /etc/ssh/sshd_config.d/10-passwords.conf
kill -HUP "$(cat /run/sshd.pid)"
# It is closed for a moment while it starts again
sleep 0.5; for _ in $(seq 50); do ss -ltn | grep -q ':22 ' && break; sleep 0.1; done
EOF
