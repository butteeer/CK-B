#!/bin/bash
# The list has exactly the four programs

expected='/opt/tools/show-log
/srv/shared/old versions/id
/usr/local/bin/search-files
/usr/local/lib/report/render'
found=$(docker exec server01 cat /home/admin/suspicious.txt | tr -d '\r' | sed 's/[[:space:]]*$//' | grep . | LC_ALL=C sort -u)
[ "$found" = "$expected" ] || { echo "The list is not right:"; echo "$found"; exit 1; }
