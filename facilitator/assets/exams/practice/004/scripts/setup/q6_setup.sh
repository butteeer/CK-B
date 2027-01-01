#!/bin/bash
# Question 6: Rotate a log that grows without end

practice-machines start server01
docker exec -i server01 bash -s <<'EOF'
useradd -r -s /usr/sbin/nologin shop
install -d -o root -g adm -m 755 /var/log/shop
install -d -o shop -g shop /run/shop
cat > /usr/local/bin/shop-orders <<'END'
#!/bin/bash
# Writes one line for every order. USR1 makes it open its log again.
log=/var/log/shop/orders.log
reopen() { if (: >> "$log") 2> /dev/null; then exec 3>> "$log"; fi; }
trap reopen USR1
echo $$ > /run/shop/orders.pid
reopen
while :; do
  number=$((number + 1))
  echo "$(date '+%F %T') order $number accepted" >&3
  sleep 1 &
  wait $!
done
END
chmod 755 /usr/local/bin/shop-orders
yes '2026-12-14 08:00:00 old entry' | head -c 3000000 > /var/log/shop/orders.log
echo >> /var/log/shop/orders.log
chown shop:adm /var/log/shop/orders.log
chmod 640 /var/log/shop/orders.log
EOF
docker exec -d -u shop server01 /usr/local/bin/shop-orders
sleep 1
mkdir -p /opt/practice
docker exec server01 cat /run/shop/orders.pid > /opt/practice/orders.pid
