#!/bin/bash
# Program, time and address

answers=$(docker exec server01 cat /home/admin/change.txt | tr -d '\r ')
grep -qx 'program=/usr/bin/sed' <<< "$answers" || { echo "The program is wrong"; exit 1; }
grep -qx 'time=13:38:37' <<< "$answers" || { echo "The time is wrong"; exit 1; }
grep -qx 'address=198.51.100.8' <<< "$answers" || { echo "The address is wrong"; exit 1; }
