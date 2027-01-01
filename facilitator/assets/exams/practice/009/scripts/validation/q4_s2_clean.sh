#!/bin/bash
# Nothing of the attacker is left, and nothing comes back

docker exec -i server01 bash -s <<'EOF'
sleep 1.5
pgrep -x fontcached > /dev/null && { echo "The program of the attacker is running"; exit 1; }
pgrep -f font-cache/refresh > /dev/null && { echo "Another program of the attacker is still running"; exit 1; }
[ ! -e /usr/local/lib/font-cache ] || { echo "Files of the attacker are still in /usr/local/lib/font-cache"; exit 1; }
grep -rqs font-cache /etc/cron.d /etc/crontab /var/spool/cron && { echo "A cron job still starts the program"; exit 1; }
[ "$(awk -F: '$3 == 0 {print $1}' /etc/passwd)" = root ] || { echo "There is still another user with the ID 0"; exit 1; }
getent passwd sysbackup > /dev/null && { echo "The user of the attacker still exists"; exit 1; }
grep -qF admin@localhost /home/admin/.ssh/authorized_keys && { echo "The key of the attacker can still be used"; exit 1; }
exit 0
EOF
