#!/bin/bash
# Question 5: Publish an internal website

. "$(dirname "$0")/network.sh"
machine internet gateway web
cable internet eth0 gateway outside
cable web eth0 gateway inside
address internet eth0 203.0.113.10/24
address gateway outside 203.0.113.1/24
address gateway inside 192.168.50.1/24
address web eth0 192.168.50.20/24
ip -n web route add default via 192.168.50.1
on gateway sysctl -qw net.ipv4.ip_forward=1
web web 80
web internet 80
