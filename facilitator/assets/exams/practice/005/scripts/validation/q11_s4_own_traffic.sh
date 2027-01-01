#!/bin/bash
# The server itself can still work, and it answers to ping

. "$(dirname "$0")/firewall.sh"
try visitor 10.90.0.10 5432 closed &
try server 10.90.1.20 8000 open &
try server '[fd00:90:1::20]' 8000 open &
try server 127.0.0.1 5432 open &
try server '[::1]' 5432 open &
ip netns exec visitor ping -c 1 -W 1 10.90.0.10 > /dev/null || echo "The server does not answer to ping" >> "$failed"
ip netns exec visitor ping -c 1 -W 1 fd00:90::10 > /dev/null || echo "The server does not answer to ping with IPv6" >> "$failed"
result
