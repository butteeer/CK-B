#!/bin/bash
# The settings are still secret and unchanged

docker exec -u stock server01 cat /etc/stock-sync/main.conf | cmp - <(printf '%s\n' 'warehouse=Hamburg' 'password=practice-only') || { echo "stock cannot read the settings, or they were changed"; exit 1; }
docker exec -u nobody server01 cat /etc/stock-sync/main.conf > /dev/null 2>&1 && { echo "Everybody can read the settings"; exit 1; }
exit 0
