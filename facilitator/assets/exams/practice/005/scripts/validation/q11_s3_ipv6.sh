#!/bin/bash
# The same with IPv6

. "$(dirname "$0")/firewall.sh"
# Forget the neighbours, so that they have to be found through the firewall
for machine in server visitor admin; do ip -n $machine -6 neighbor flush all 2> /dev/null; done
try visitor '[fd00:90::10]' 80 open &
try admin '[fd00:90:1::10]' 22 open &
for port in 22 5432 8081; do try visitor "[fd00:90::10]" $port closed & done
for port in 5432 8081; do try admin "[fd00:90:1::10]" $port closed & done
result
