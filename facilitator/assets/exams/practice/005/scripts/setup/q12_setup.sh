#!/bin/bash
# Question 12: Use a second line when the first one fails

. "$(dirname "$0")/network.sh"
machine client router1 router2 server
cable client line1 router1 client
cable client line2 router2 client
cable router1 server server line1
cable router2 server server line2
address client line1 10.101.0.2/24
address router1 client 10.101.0.1/24
address client line2 10.102.0.2/24
address router2 client 10.102.0.1/24
address router1 server 10.103.0.1/24
address server line1 10.103.0.2/24
address router2 server 10.104.0.1/24
address server line2 10.104.0.2/24
address server lo 10.200.0.10/32
for router in router1 router2; do on $router sysctl -qw net.ipv4.ip_forward=1; done
ip -n router1 route add 10.200.0.0/24 via 10.103.0.2
ip -n router2 route add 10.200.0.0/24 via 10.104.0.2
ip -n server route add 10.101.0.0/24 via 10.103.0.1
ip -n server route add 10.102.0.0/24 via 10.104.0.1
ip -n client route add 10.200.0.0/24 via 10.101.0.1
web server 80
