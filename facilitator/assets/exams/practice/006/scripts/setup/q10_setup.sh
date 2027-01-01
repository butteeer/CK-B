#!/bin/bash
# Question 10: An account only for file transfer

practice-machines start server01
mkdir -p /tmp/exam/partner
rm -f /tmp/exam/partner/key /tmp/exam/partner/key.pub
ssh-keygen -q -t ed25519 -N '' -C partner -f /tmp/exam/partner/key
docker exec -i server01 bash -s <<'EOF'
useradd -m -s /bin/bash partner
mkdir -p /srv/exchange/partner/upload
echo 'Prices of January' > /srv/exchange/partner/prices.txt
chown -R partner: /srv/exchange/partner
EOF
docker exec -i server01 install -D -m 600 -o partner -g partner /dev/stdin /home/partner/.ssh/authorized_keys < /tmp/exam/partner/key.pub
docker exec server01 chown partner: /home/partner/.ssh
docker exec -d server01 bash -c 'while :; do echo "internal service" | nc -l -N 127.0.0.1 8080; done'
