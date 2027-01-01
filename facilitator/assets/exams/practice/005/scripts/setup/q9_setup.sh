#!/bin/bash
# Question 9: Build a container network by hand

. "$(dirname "$0")/network.sh"
machine internet host01 box1 box2
cable host01 eth0 internet eth0
address host01 eth0 203.0.113.20/24
address internet eth0 203.0.113.10/24
web internet 80
