#!/bin/bash
# The firewall still protects the server

. "$(dirname "$0")/company.sh"
[ "$(page)" = 'Welcome to the shop' ] || fail "The website does not work"
docker exec app iptables -S INPUT | grep -qx -- '-P INPUT DROP' || fail "The firewall does not refuse everything else any more"
curl -s --max-time 2 "http://$(address app):8080/" > /dev/null && fail "Other computers than the proxy can reach port 8080 too"
docker exec old-app curl -s --max-time 2 "http://$(address app):8080/" > /dev/null && fail "The old server can reach port 8080 too"
timeout 8 ssh -o BatchMode=yes app true 2> /dev/null || fail "ssh app does not work any more"
