#!/bin/bash
# The evidence is saved

docker exec -i server01 bash -s <<'EOF'
cd /home/admin/evidence 2> /dev/null || { echo "The folder /home/admin/evidence does not exist"; exit 1; }
[ "$(sha256sum < program | cut -d' ' -f1)" = "$(cat /root/.program-before)" ] || { echo "program is not the program of the attacker"; exit 1; }
[ "$(tr -d ' \n' < sha256.txt | head -c 64)" = "$(cat /root/.program-before)" ] || { echo "sha256.txt does not start with the checksum of the program"; exit 1; }
grep -q 'font-cache/refresh' cron.txt || { echo "cron.txt does not have the job of the attacker"; exit 1; }
grep -qF "$(grep admin@localhost /root/.keys-before)" key.txt || { echo "key.txt does not have the key of the attacker"; exit 1; }
EOF
