#!/bin/bash
# The large log was rotated once

docker exec -i server01 bash -s <<'EOF'
cd /var/log/shop || exit 1
gzip -t orders.log.1.gz || { echo "There is no compressed old log"; exit 1; }
[ "$(stat -c %s orders.log)" -lt 1000000 ] || { echo "The log is still large"; exit 1; }
EOF
