#!/bin/bash
# Question 8: Protect a website with HTTP headers

practice-machines start server01
docker exec -i server01 bash -s <<'EOF'
mkdir -p /etc/nginx/tls /var/www/shop
openssl req -x509 -newkey rsa:2048 -nodes -days 30 -subj '/CN=shop.example' -keyout /etc/nginx/tls/shop.key -out /etc/nginx/tls/shop.crt 2> /dev/null
echo '<h1>Shop</h1>' > /var/www/shop/index.html
cat > /etc/nginx/sites-available/default <<'CONF'
server {
    listen 443 ssl;
    server_name shop.example;
    ssl_certificate     /etc/nginx/tls/shop.crt;
    ssl_certificate_key /etc/nginx/tls/shop.key;
    root /var/www/shop;

    location / {
        try_files $uri $uri/ =404;
    }

    location /api/ {
        add_header Cache-Control "no-store";
        default_type application/json;
        return 200 '{"status": "ok"}\n';
    }
}
CONF
nginx
EOF
