#!/bin/bash
# No commands, and no tunnels into the internal network

. "$(dirname "$0")/partner.sh"
transfer <<< 'pwd' > /dev/null || { echo "The file transfer does not work"; exit 1; }
timeout 10 ssh "${options[@]}" partner@server01 'echo hello' 2> /dev/null | grep -q hello && { echo "The partner can run commands"; exit 1; }
timeout 6 ssh "${options[@]}" -N -L 127.0.0.1:18080:127.0.0.1:8080 partner@server01 2> /dev/null &
for _ in $(seq 20); do ss -ltn | grep -q ':18080 ' && break; sleep 0.1; done
answer=$(nc -w 2 127.0.0.1 18080 < /dev/null 2> /dev/null)
kill $! 2> /dev/null
[ "$answer" = 'internal service' ] && { echo "The partner can open tunnels to internal services"; exit 1; }
exit 0
