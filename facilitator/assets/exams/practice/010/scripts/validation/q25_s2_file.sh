#!/bin/bash
# The configuration file is the one that the node uses

. "$(dirname "$0")/../vm.sh"
# The container runtime takes the first file with one of these endings
expected=$(on worker1 <<< 'ls /etc/cni/net.d | LC_ALL=C sort | grep -E "\.(conf|conflist|json)$" | head -n 1')
[ -n "$expected" ] && [ "$(tr -d '[:space:]' < /tmp/exam/network/file.txt)" = "/etc/cni/net.d/$expected" ]
