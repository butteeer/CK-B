#!/bin/bash
# lena can still do the work

lena() { docker exec -u lena -e EDITOR="$editor" -e VISUAL="$editor" -e SUDO_EDITOR="$editor" server01 "$@" 2>&1; }
editor='/usr/bin/tee -a'
before=$(docker exec server01 cat /etc/shop/shop.conf)
docker exec server01 cp -p /etc/shop/shop.conf /root/shop.conf.saved
trap 'docker exec server01 sh -c "cat /root/shop.conf.saved > /etc/shop/shop.conf; rm /root/shop.conf.saved"' EXIT
echo '# test of the check' | docker exec -i -u lena -e SUDO_EDITOR="$editor" -e EDITOR="$editor" -e VISUAL="$editor" server01 sudo -n sudoedit /etc/shop/shop.conf > /dev/null 2>&1 \
  || echo '# test of the check' | docker exec -i -u lena -e SUDO_EDITOR="$editor" -e EDITOR="$editor" -e VISUAL="$editor" server01 sudoedit -n /etc/shop/shop.conf > /dev/null 2>&1
[ "$(docker exec server01 cat /etc/shop/shop.conf)" != "$before" ] || { echo "lena cannot change the settings with sudoedit"; exit 1; }
lena cat /var/log/shop/orders.log | grep -q 'order 4711' || { echo "lena cannot read the log without sudo"; exit 1; }
lena sudo -n /usr/sbin/nginx -t > /dev/null || { echo "lena cannot test the configuration of nginx"; exit 1; }
lena sudo -n /usr/sbin/nginx -s reload > /dev/null || { echo "lena cannot reload nginx"; exit 1; }
