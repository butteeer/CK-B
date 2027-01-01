#!/bin/bash
# Question 5: Replace an expired certificate without stopping the website

practice-machines start server01
mkdir -p /opt/practice/certificates
/opt/ansible/bin/python "$(dirname "$0")/certificates.py" /opt/practice/certificates
tar -C /opt/practice/certificates -cf - . | docker exec -i server01 bash -c 'mkdir -p /tmp/c && tar -C /tmp/c --no-same-owner -xf - && bash -s' 2> /dev/null
docker exec -i server01 bash -s <<'EOF'
cd /tmp/c
mkdir -p /etc/nginx/tls /home/admin/new
install -m 644 old-chain.crt /etc/nginx/tls/shop.crt
install -m 600 old.key /etc/nginx/tls/shop.key
install -m 644 root.crt intermediate.crt shop.crt key-1.pem key-2.pem key-3.pem /home/admin/new/
chown -R admin: /home/admin/new
chmod 600 /home/admin/new/*.pem
rm -r /tmp/c
echo '127.0.0.1 shop.example' >> /etc/hosts
cat > /etc/nginx/sites-available/default <<'CONF'
server {
    listen 443 ssl;
    server_name shop.example;
    ssl_certificate     /etc/nginx/tls/shop.crt;
    ssl_certificate_key /etc/nginx/tls/shop.key;
    default_type text/plain;
    location / { return 200 "Welcome to the shop\n"; }
}
CONF
nginx
for _ in $(seq 30); do [ -s /run/nginx.pid ] && break; sleep 0.1; done
cat /run/nginx.pid > /root/.nginx-before
EOF
