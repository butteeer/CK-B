#!/bin/bash
# Solved in the network, not on the two machines or on the line of the provider

"$(dirname "$0")/q10_s1_download.sh" || exit 1
mtu() { ip -n "$1" -j link show dev "$2" | jq -r '.[0].mtu'; }
[ "$(mtu server eth0) $(mtu client eth0) $(mtu router1 tunnel) $(mtu router2 tunnel)" = '1500 1500 1400 1400' ] || { echo "An MTU was changed"; exit 1; }
for machine in server client; do
  ip -n "$machine" route show | grep -qE 'mtu|advmss' && { echo "A route of $machine was changed"; exit 1; }
  [ "$(ip netns exec "$machine" sysctl -n net.ipv4.tcp_mtu_probing)" = 0 ] || { echo "$machine was changed"; exit 1; }
  [ -z "$(ip netns exec "$machine" nft list ruleset 2> /dev/null)" ] || { echo "$machine has firewall rules"; exit 1; }
done
exit 0
