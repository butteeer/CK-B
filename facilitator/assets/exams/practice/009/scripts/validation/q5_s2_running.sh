#!/bin/bash
# nginx was not stopped, and the key is protected

"$(dirname "$0")/q5_s1_trusted.sh" > /dev/null || { echo "The new certificate does not work yet"; exit 1; }
docker exec -i server01 bash -s <<'EOF'
[ "$(pgrep -o -x nginx)" = "$(cat /root/.nginx-before)" ] || { echo "nginx was stopped and started again"; exit 1; }
key=$(nginx -T 2> /dev/null | awk '$1 == "ssl_certificate_key" {sub(";", "", $2); print $2}' | tail -1)
[ "$(stat -L -c '%U %a' "$key")" = 'root 600' ] || [ "$(stat -L -c '%U %a' "$key")" = 'root 400' ] || { echo "$key can be read by others than root"; exit 1; }
cat "$key" | cmp -s - /home/admin/new/key-2.pem || openssl pkey -in "$key" -pubout 2> /dev/null | cmp -s - <(openssl x509 -in /home/admin/new/shop.crt -noout -pubkey) || { echo "The key does not belong to the certificate"; exit 1; }
EOF
