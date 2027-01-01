#!/bin/bash
# Question 12: Restore one exact day

practice-machines start server01
docker exec -i server01 bash -s <<'EOF'
mkdir -p /srv/notes/ideas /backup
cd /srv/notes
save() { tar -C /srv -czf "/backup/notes-$1.tar.gz" -g /backup/notes.snar notes; sleep 1.1; }
echo 'Plan, first version' > plan.txt
echo 'Old prices' > prices.txt
echo 'Garden' > ideas/garden.txt
echo 'Boat' > ideas/boat.txt
save 2026-12-13-full
echo 'Plan, Monday' > plan.txt
echo 'Meeting on Monday' > monday.txt
save 2026-12-14
echo 'Plan, Tuesday' > plan.txt
rm prices.txt ideas/boat.txt
echo 'Meeting on Tuesday' > ideas/tuesday.txt
save 2026-12-15
echo 'xxxxxxxx' > plan.txt
echo 'xxxxxxxx' > monday.txt
rm ideas/garden.txt
echo 'Pay now' > README-NOW.txt
save 2026-12-16
cd /
rm -rf /srv/notes
chown -R admin: /backup /srv
EOF
