#!/bin/bash
# The bridge has its address and two cables

[ "$(ip -n host01 -j -4 address show dev br0 | jq -r '.[].addr_info[] | "\(.local)/\(.prefixlen)"')" = 10.80.0.1/24 ] || { echo "br0 does not have the address 10.80.0.1/24"; exit 1; }
[ "$(ip -n host01 -j link show master br0 | jq length)" -ge 2 ] || { echo "Fewer than two interfaces are connected to br0"; exit 1; }
