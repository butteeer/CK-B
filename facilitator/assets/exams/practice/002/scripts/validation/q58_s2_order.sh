#!/bin/bash
# The latest event is at the bottom

kubectl create -f /tmp/exam/.events.json > /dev/null 2>&1 # in case they have expired
order=$(bash /tmp/exam/events/warnings.sh | grep -oE 'scanner-9c1d|packer-6d9f|weigher-44fa|sorter-58c7' | uniq | tr '\n' ' ')
[ "$order" = "scanner-9c1d packer-6d9f weigher-44fa sorter-58c7 " ]
