#!/bin/bash
# Outside, the boxes appear with the address of the host

for box in box1 box2; do
  page=$(ip netns exec "$box" curl -s --max-time 3 http://203.0.113.10)
  [[ "$page" == *client=203.0.113.20 ]] || { echo "$box does not reach the internet: $page"; exit 1; }
done
