#!/bin/bash
# Question 5: Replace dangerous sudo rules

practice-machines start server01
docker exec -i server01 bash -s <<'EOF'
useradd -m -s /bin/bash lena
mkdir -p /etc/shop /var/log/shop
echo 'currency=EUR' > /etc/shop/shop.conf
echo '2026-12-14 order 4711' > /var/log/shop/orders.log
chmod 644 /etc/shop/shop.conf
chmod 750 /var/log/shop; chmod 640 /var/log/shop/orders.log
cat > /etc/sudoers.d/lena <<'CONF'
# lena takes care of the shop
lena ALL=(root) NOPASSWD: /usr/bin/vim /etc/shop/shop.conf
lena ALL=(root) NOPASSWD: /usr/bin/less /var/log/shop/*
lena ALL=(root) NOPASSWD: /usr/sbin/nginx
CONF
chmod 440 /etc/sudoers.d/lena
nginx
EOF
