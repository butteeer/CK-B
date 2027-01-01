#!/bin/bash
# About three of four requests go to web1

# After a failure, for example in the third check, nginx leaves a server out for 10 seconds
for _ in $(seq 11); do
  curl -s --max-time 2 'http://10.71.0.10/?[1-8]' | grep -q '^web1 ' && break
  curl -s --max-time 2 http://10.71.0.10/ | grep -q '^web2 ' || break
  sleep 1
done
answers=$(timeout 15 curl -s --max-time 5 'http://10.71.0.10/?[1-200]')
first=$(grep -c '^web1 ' <<< "$answers"); second=$(grep -c '^web2 ' <<< "$answers")
[ $((first + second)) = 200 ] && [ "$first" -ge 135 ] && [ "$first" -le 165 ] || { echo "Of 200 requests, web1 got $first and web2 $second"; exit 1; }
