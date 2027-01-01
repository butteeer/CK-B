#!/bin/bash
# HTTP for everybody, and nothing else for visitors

. "$(dirname "$0")/firewall.sh"
try visitor 10.90.0.10 80 open &
try admin 10.90.1.10 80 open &
for port in 22 5432 8081; do try visitor 10.90.0.10 $port closed & done
result
