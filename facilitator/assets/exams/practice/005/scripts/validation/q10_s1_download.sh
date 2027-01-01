#!/bin/bash
# The large file arrives completely

ip -n server route flush cache
size=$(ip netns exec client curl -s --max-time 5 -o /dev/null -w '%{size_download}' http://10.1.0.10/large)
[ "$size" = 1000000 ] || { echo "Only $size of 1000000 bytes arrived"; exit 1; }
