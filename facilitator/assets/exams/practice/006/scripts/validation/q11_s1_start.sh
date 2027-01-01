#!/bin/bash
# The program runs as the user status, and can be started again in the same way

docker exec -i server01 bash -s <<'EOF'
pid=$(ss -ltnpH 'sport = :443' | grep -oP 'pid=\K[0-9]+' | head -1)
[ -n "$pid" ] && [ "$(stat -c %U /proc/$pid)" = status ] || { echo "No program of the user status listens on port 443"; exit 1; }
curl -s --max-time 3 http://127.0.0.1:443 | grep -q 'status: ok' || { echo "The page does not answer"; exit 1; }
kill "$pid"; for _ in $(seq 20); do kill -0 "$pid" 2> /dev/null || break; sleep 0.1; done
setsid sudo -u status status-page > /dev/null 2>&1 < /dev/null &
for _ in $(seq 20); do curl -s --max-time 1 http://127.0.0.1:443 | grep -q 'status: ok' && exit 0; sleep 0.1; done
echo 'sudo -u status status-page does not work'; exit 1
EOF
