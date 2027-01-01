#!/bin/bash
# Question 7: Free space that nobody can see

practice-machines start server01 --tmpfs /data:size=64m
docker exec -i server01 bash -s <<'EOF'
useradd -r -s /usr/sbin/nologin export
chmod 1777 /data
echo 'Customers of 2026' > /data/customers.txt
install -d -o export /run/export
cat > /usr/local/bin/export-worker <<'END'
#!/bin/bash
# Writes the export, and waits for the next order
exec 3> /data/export.tmp
head -c 63000000 /dev/zero >&3
rm /data/export.tmp
while :; do date +%s > /run/export/alive; sleep 1; done
END
chmod 755 /usr/local/bin/export-worker
EOF
docker exec -d -u export server01 /usr/local/bin/export-worker
for _ in $(seq 20); do docker exec server01 test -s /run/export/alive && break; sleep 0.3; done
mkdir -p /opt/practice
docker exec server01 pgrep -o -f export-worker > /opt/practice/worker.pid
