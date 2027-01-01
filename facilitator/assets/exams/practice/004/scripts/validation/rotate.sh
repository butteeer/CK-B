#!/bin/bash
# Lets the log grow and rotates it several times. Everything is put back afterwards.
# Prints what was found as "name=value".

docker exec -i server01 bash -s <<'EOF'
rule=/etc/logrotate.d/shop
[ -f "$rule" ] || { echo "error=no rule"; exit 1; }
cd /var/log/shop || exit 1
mkdir -p /tmp/practice-check && cp -a /var/log/shop/. /tmp/practice-check/ || exit 1
restore() {
  find /var/log/shop -mindepth 1 -delete
  cp -a /tmp/practice-check/. /var/log/shop/
  rm -rf /tmp/practice-check /tmp/practice-check.state
  pkill -USR1 -u shop -f shop-orders
}
trap restore EXIT
for _ in 1 2 3 4 5 6 7; do
  yes 'check' | head -c 1500000 >> orders.log
  logrotate -s /tmp/practice-check.state "$rule" > /dev/null 2>&1
done
echo "old=$(ls | grep -c '^orders\.log\.')"
echo "compressed=$(for file in orders.log.[1-5].gz; do gzip -t "$file" 2> /dev/null && echo x; done | wc -l)"
sleep 1.5
before=$(stat -c %i orders.log)
echo "lines=$(grep -c 'order .* accepted' orders.log)"
echo "access=$(stat -c '%U:%G %a' orders.log)"
logrotate -s /tmp/practice-check.state "$rule" > /dev/null 2>&1
[ "$(stat -c %i orders.log)" = "$before" ] && echo "small=kept"
exit 0
EOF
