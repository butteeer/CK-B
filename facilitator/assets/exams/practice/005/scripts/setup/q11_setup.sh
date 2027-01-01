#!/bin/bash
# Question 11: Protect a server with a firewall

. "$(dirname "$0")/network.sh"
machine server visitor admin
cable visitor eth0 server public
cable admin eth0 server management
address server public 10.90.0.10/24 fd00:90::10/64
address server management 10.90.1.10/24 fd00:90:1::10/64
address visitor eth0 10.90.0.20/24 fd00:90::20/64
address admin eth0 10.90.1.20/24 fd00:90:1::20/64
ip -n visitor route add 10.90.1.0/24 via 10.90.0.10
ip -n visitor -6 route add fd00:90:1::/64 via fd00:90::10
web server 22 80 5432 8081
web admin 8000
