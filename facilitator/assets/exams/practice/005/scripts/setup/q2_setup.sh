#!/bin/bash
# Question 2: Addresses work, names do not

. "$(dirname "$0")/network.sh"
machine office dns intranet
plug office 10.50.0.20/24
plug dns 10.50.0.53/24
plug intranet 10.50.0.80/24
web intranet 80
on dns dnsmasq --no-resolv --no-hosts --listen-address=10.50.0.53 --bind-interfaces --pid-file=/opt/practice/dns.pid \
  --host-record=intranet.company.example,10.50.0.80 --host-record=printer.company.example,10.50.0.90 --local=/example/
mkdir -p /etc/netns/office
printf '%s\n' '# DNS server of the company' 'nameserver 10.50.0.35' 'options timeout:1 attempts:1' > /etc/netns/office/resolv.conf
