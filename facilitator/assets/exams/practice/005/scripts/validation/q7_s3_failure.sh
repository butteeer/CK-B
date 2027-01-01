#!/bin/bash
# Without web1, every request still gets an answer

trap 'docker exec web1 nginx 2> /dev/null' EXIT
docker exec web1 nginx -s stop 2> /dev/null
sleep 0.5
answers=$(timeout 15 curl -s --max-time 5 'http://10.71.0.10/?[1-20]')
[ "$(grep -c '^web2 ' <<< "$answers")" = 20 ] || { echo "Requests fail when web1 is down"; exit 1; }
