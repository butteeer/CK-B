#!/bin/bash
# Question 10: Small requests work, large ones hang

. "$(dirname "$0")/network.sh"
machine server router1 router2 client
cable server eth0 router1 server
cable router1 tunnel router2 tunnel
cable client eth0 router2 client
ip -n router1 link set tunnel mtu 1400
ip -n router2 link set tunnel mtu 1400
address server eth0 10.1.0.10/24
address router1 server 10.1.0.1/24
address router1 tunnel 10.9.0.1/30
address router2 tunnel 10.9.0.2/30
address router2 client 10.2.0.1/24
address client eth0 10.2.0.10/24
ip -n server route add default via 10.1.0.1
ip -n client route add default via 10.2.0.1
ip -n router1 route add 10.2.0.0/24 via 10.9.0.2
ip -n router2 route add 10.1.0.0/24 via 10.9.0.1
for router in router1 router2; do on $router sysctl -qw net.ipv4.ip_forward=1; done
# Somebody wanted to make the router "invisible"
on router1 iptables -A INPUT -p icmp --icmp-type timestamp-request -j DROP
on router1 iptables -A OUTPUT -p icmp --icmp-type destination-unreachable -j DROP
web server 80
