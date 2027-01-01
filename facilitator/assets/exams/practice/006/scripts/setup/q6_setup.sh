#!/bin/bash
# Question 6: Create a certificate authority for a website

practice-machines start server01
mkdir -p /tmp/exam/ca
docker exec -i server01 bash -s <<'EOF'
mkdir -p /etc/nginx/tls
openssl req -x509 -newkey rsa:2048 -nodes -days 1 -subj '/CN=localhost' -keyout /etc/nginx/tls/shop.key -out /etc/nginx/tls/shop.crt 2> /dev/null
chmod 600 /etc/nginx/tls/shop.key
cat > /etc/nginx/sites-available/default <<'CONF'
server {
    listen 443 ssl;
    server_name shop.example www.shop.example;
    ssl_certificate     /etc/nginx/tls/shop.crt;
    ssl_certificate_key /etc/nginx/tls/shop.key;
    location / { return 200 "Welcome to the shop\n"; }
}
CONF
nginx
EOF
