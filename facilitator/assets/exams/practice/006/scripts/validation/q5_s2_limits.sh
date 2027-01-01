#!/bin/bash
# No way to become root is left

lena() { docker exec -u lena server01 timeout 5 "$@" > /dev/null 2>&1 < /dev/null; }
[ "$(docker exec server01 sudo -l -U lena | grep -c '(')" -gt 0 ] || { echo "lena has no sudo rules"; exit 1; }
deny() { if lena "$@"; then echo "lena may still run: $*"; exit 1; fi; }
deny sudo -n vim -es -c 'qa!' /etc/shop/shop.conf
deny sudo -n less /var/log/shop/orders.log
deny sudo -n less /var/log/shop/../../../etc/shadow
deny sudo -n nginx -v
deny sudo -n nginx -t -c /etc/nginx/nginx.conf
deny sudo -n cat /etc/shadow
deny sudo -n true
deny env SUDO_EDITOR=/bin/true sudoedit -n /etc/shadow
deny env SUDO_EDITOR=/bin/true sudoedit -n /etc/shop/other.conf
for path in /etc/shop /etc/shop/shop.conf /var/log/shop /var/log/shop/orders.log /etc/nginx/nginx.conf; do
  if lena test -w $path; then echo "lena can change $path without sudo"; exit 1; fi
done
if docker exec -u nobody server01 cat /var/log/shop/orders.log > /dev/null 2>&1; then echo "Everybody can read the log"; exit 1; fi
exit 0
