#!/bin/bash
# The partner sees only the folder, reads the prices and uploads files

. "$(dirname "$0")/partner.sh"
admin_works || { echo "admin cannot log in any more"; exit 1; }
work=$(mktemp -d); trap 'rm -rf "$work"; docker exec server01 rm -f /srv/exchange/partner/upload/check.txt' EXIT
echo test > "$work/check.txt"
transfer <<< "get /prices.txt $work/prices.txt
put $work/check.txt /upload/check.txt" > "$work/log" || { echo "The transfer fails: $(tail -1 "$work/log")"; exit 1; }
grep -q 'January' "$work/prices.txt" && docker exec server01 grep -q test /srv/exchange/partner/upload/check.txt || { echo "The files did not arrive"; exit 1; }
transfer <<< 'ls /etc/passwd' > /dev/null && { echo "The partner can see the other files of the server"; exit 1; }
exit 0
