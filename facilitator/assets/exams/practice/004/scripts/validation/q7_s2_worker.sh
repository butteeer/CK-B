#!/bin/bash
# The same process still works

used=$(docker exec server01 df --output=pcent /data | tail -1 | tr -dc 0-9)
[ "$used" -lt 20 ] || { echo "/data is still $used% full"; exit 1; }
[ "$(docker exec server01 pgrep -o -f export-worker)" = "$(cat /opt/practice/worker.pid)" ] || { echo "The worker was stopped or restarted"; exit 1; }
age=$(( $(date +%s) - $(docker exec server01 cat /run/export/alive) ))
[ "$age" -lt 5 ] || { echo "The worker does not work any more"; exit 1; }
