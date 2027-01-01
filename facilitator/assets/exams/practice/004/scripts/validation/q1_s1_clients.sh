#!/bin/bash
# The five right addresses, in any order

found=$(docker exec server01 cat /home/admin/top-errors.txt | grep -oE '([0-9]+\.){3}[0-9]+' | sort)
expected=$(printf '%s\n' 203.0.113.41 198.51.100.7 203.0.113.118 198.51.100.93 203.0.113.9 | sort)
[ "$found" = "$expected" ] || { echo "These are not the five addresses with the most errors"; exit 1; }
