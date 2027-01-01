#!/bin/bash
# The list has exactly the four files

expected='/srv/shop/.cache/old/session.dat
/srv/shop/bin/backup.sh
/srv/shop/config/payment.conf
/srv/shop/price lists/summer 2026.csv'
found=$(docker exec server01 cat /home/admin/writable.txt | tr -d '\r' | sed 's/[[:space:]]*$//' | grep . | LC_ALL=C sort -u)
[ "$found" = "$expected" ] || { echo "The list is not right:"; echo "$found"; exit 1; }
