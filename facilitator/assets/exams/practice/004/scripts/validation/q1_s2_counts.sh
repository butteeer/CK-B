#!/bin/bash
# Counts and order

found=$(docker exec server01 cat /home/admin/top-errors.txt | awk 'NF {print $1, $2}')
expected='61 203.0.113.41
47 198.51.100.7
38 203.0.113.118
29 198.51.100.93
23 203.0.113.9'
[ "$found" = "$expected" ] || { echo "The counts or their order are wrong"; exit 1; }
