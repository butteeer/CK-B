#!/bin/bash
# The networks reach each other, with their own addresses

ip netns exec lab ping -c 1 -W 2 10.1.0.10 > /dev/null || { echo "lab does not reach office"; exit 1; }
page=$(ip netns exec office curl -s --max-time 3 http://10.2.0.10)
[[ "$page" == *client=10.1.0.10 ]] || { echo "The website in the lab does not answer, or it does not see the address of office: $page"; exit 1; }
