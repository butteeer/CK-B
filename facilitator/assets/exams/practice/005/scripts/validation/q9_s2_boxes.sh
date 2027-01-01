#!/bin/bash
# The boxes reach each other and the host

for pair in 'box1 10.80.0.12' 'box2 10.80.0.11' 'box1 10.80.0.1' 'box2 10.80.0.1'; do
  set -- $pair
  ip netns exec "$1" ping -c 1 -W 2 "$2" > /dev/null || { echo "$1 does not reach $2"; exit 1; }
done
