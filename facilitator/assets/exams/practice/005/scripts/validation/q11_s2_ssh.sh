#!/bin/bash
# SSH only from the management network, which cannot reach the other ports either

. "$(dirname "$0")/firewall.sh"
try admin 10.90.1.10 22 open &
try visitor 10.90.0.10 22 closed &
try visitor 10.90.1.10 22 closed &
for port in 5432 8081; do try admin 10.90.1.10 $port closed & done
result
