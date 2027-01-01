#!/bin/bash
# Question 4: Clean a server after an attack. The "program of the attacker" is only a copy of sleep.

practice-machines start server01
docker exec -i server01 bash -s <<'EOF'
useradd -m -s /bin/bash maria
useradd -m -s /bin/bash jonas
mkdir -p /srv/shop /usr/local/lib/font-cache
ssh-keygen -q -t ed25519 -N '' -C maria@office -f /tmp/maria
ssh-keygen -q -t ed25519 -N '' -C admin@localhost -f /tmp/other
cat /tmp/maria.pub >> /home/admin/.ssh/authorized_keys
cat /tmp/other.pub >> /home/admin/.ssh/authorized_keys
cp /home/admin/.ssh/authorized_keys /root/.keys-before
rm /tmp/maria* /tmp/other*

cat > /home/admin/approved.txt <<'TEXT'
What belongs on this server
---------------------------
Users who may log in:  root, admin, maria, jonas
Keys of admin:         "practice" and "maria@office"
Jobs in /etc/cron.d:   e2scrub_all, shop-report
Programs:              start-server, nginx, sshd, cron, /srv/shop/stock-watch
TEXT
chown admin: /home/admin/approved.txt

printf '#!/bin/bash\n# Watches the stock of the shop\nwhile true; do date > /srv/shop/last-check; sleep 30; done\n' > /srv/shop/stock-watch
chmod 755 /srv/shop/stock-watch
echo '15 6 * * * maria /usr/bin/wc -l /var/log/nginx/access.log > /home/maria/report.txt' > /etc/cron.d/shop-report
nginx
setsid /srv/shop/stock-watch > /dev/null 2>&1 < /dev/null &

# What the attacker has left
useradd -o -u 0 -g 0 -M -d /root -s /bin/bash sysbackup
cp /usr/bin/sleep /usr/local/lib/font-cache/data
echo "$(date +%s%N)" >> /usr/local/lib/font-cache/data
cat > /usr/local/lib/font-cache/refresh <<'PROGRAM'
#!/bin/bash
while true; do
  if ! pgrep -x fontcached > /dev/null; then
    cp /usr/local/lib/font-cache/data /tmp/fontcached
    chmod 755 /tmp/fontcached
    setsid /tmp/fontcached 90000000 > /dev/null 2>&1 < /dev/null &
    sleep 0.2
    rm -f /tmp/fontcached
  fi
  sleep 1
done
PROGRAM
chmod 755 /usr/local/lib/font-cache/refresh
sha256sum < /usr/local/lib/font-cache/data | cut -d' ' -f1 > /root/.program-before
echo '*/10 * * * * root pgrep -f font-cache/refresh > /dev/null || setsid /usr/local/lib/font-cache/refresh > /dev/null 2>&1 &' > /etc/cron.d/font-cache
setsid /usr/local/lib/font-cache/refresh > /dev/null 2>&1 < /dev/null &
for _ in $(seq 20); do pgrep -x fontcached > /dev/null && break; sleep 0.1; done
sleep 0.3
EOF
