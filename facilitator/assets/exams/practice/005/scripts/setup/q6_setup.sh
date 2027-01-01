#!/bin/bash
# Question 6: Run a small DNS server

. "$(dirname "$0")/network.sh"
machine client dns provider
plug client 10.60.0.20/24
plug dns 10.60.0.53/24
plug provider 10.60.0.1/24
# The provider has an answer for every name, also for wrong ones
on provider dnsmasq --no-resolv --no-hosts --listen-address=10.60.0.1 --bind-interfaces --pid-file=/opt/practice/provider.pid \
  --address=/outside.example/198.51.100.25 --address=/lab.example/192.0.2.99
