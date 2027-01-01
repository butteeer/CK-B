#!/bin/bash
# The program was not restarted and writes to the new file

result=$("$(dirname "$0")/rotate.sh") || { echo "$result"; exit 1; }
grep -q '^old=[1-9]' <<< "$result" || { echo "The log is not rotated"; exit 1; }
grep -q '^lines=[1-9]' <<< "$result" || { echo "The program does not write to the new log"; exit 1; }
grep -qx 'access=shop:adm 640' <<< "$result" || { echo "Owner or rights of the new log are wrong: $result"; exit 1; }
[ "$(docker exec server01 pgrep -o -u shop -f shop-orders)" = "$(cat /opt/practice/orders.pid)" ] || { echo "The program was restarted"; exit 1; }
