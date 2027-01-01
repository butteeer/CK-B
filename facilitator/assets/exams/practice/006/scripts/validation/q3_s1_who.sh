#!/bin/bash
# Address and account of the attacker

answers=$(docker exec server01 cat /home/admin/attack.txt | tr -d '\r ')
grep -qx 'address=198.51.100.23' <<< "$answers" || { echo "The address is wrong"; exit 1; }
grep -qx 'user=backup' <<< "$answers" || { echo "The user is wrong"; exit 1; }
