#!/bin/bash
# Time of the first login, and number of failed attempts from the address before it

answers=$(docker exec server01 cat /home/admin/attack.txt | tr -d '\r ')
grep -qx 'time=07:15:30' <<< "$answers" || { echo "The time is wrong"; exit 1; }
grep -qx 'failed=64' <<< "$answers" || { echo "The number of failed attempts is wrong"; exit 1; }
