#!/bin/bash
# Everything that belongs on the server is still there

"$(dirname "$0")/q4_s2_clean.sh" > /dev/null || { echo "The server is not clean yet"; exit 1; }
[ "$(timeout 10 ssh -o BatchMode=yes server01 whoami 2> /dev/null)" = admin ] || { echo "ssh server01 does not work any more"; exit 1; }
docker exec -i server01 bash -s <<'EOF'
for user in maria jonas; do getent passwd $user > /dev/null && [ -d /home/$user ] || { echo "The user $user is missing"; exit 1; }; done
grep -qF "$(grep maria@office /root/.keys-before)" /home/admin/.ssh/authorized_keys || { echo "The key of maria is missing"; exit 1; }
[ -e /etc/cron.d/shop-report ] && [ -e /etc/cron.d/e2scrub_all ] || { echo "A cron job that belongs here is missing"; exit 1; }
pgrep -f /srv/shop/stock-watch > /dev/null && pgrep -x nginx > /dev/null && pgrep -x cron > /dev/null || { echo "A program that belongs here does not run any more"; exit 1; }
[ -d /root ] && [ -x /usr/bin/sleep ] || { echo "Files of the system are missing"; exit 1; }
EOF
