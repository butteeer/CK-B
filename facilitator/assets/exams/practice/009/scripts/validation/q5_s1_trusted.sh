#!/bin/bash
# Clients that only know the root certificate trust the website

docker exec -i server01 bash -s <<'EOF'
answer=$(curl -s --max-time 5 --cacert /home/admin/new/root.crt https://shop.example/ 2>&1)
[ "$answer" = 'Welcome to the shop' ] || { curl -sS --max-time 5 --cacert /home/admin/new/root.crt https://shop.example/ 2>&1 | head -1; exit 1; }
served=$(openssl s_client -connect 127.0.0.1:443 -servername shop.example < /dev/null 2> /dev/null | openssl x509 -noout -fingerprint -sha256)
[ "$served" = "$(openssl x509 -in /home/admin/new/shop.crt -noout -fingerprint -sha256)" ] || { echo "The website does not use the new certificate"; exit 1; }
EOF
