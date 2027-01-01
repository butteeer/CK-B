#!/bin/bash
# The person, not the account that was used

answers=$(docker exec server01 cat /home/admin/change.txt | tr -d '\r ')
grep -qx 'user=jonas' <<< "$answers" || { echo "The user is wrong"; exit 1; }
