#!/bin/bash
# The network plugin is the one that the node uses

. "$(dirname "$0")/../vm.sh"
# What the container runtime has loaded, whatever plugin that is
expected=$(on worker1 <<< 'crictl info' | jq -r '.cniconfig.Networks[] | select(.IFName == "eth0") | .Config.Plugins[0].Network.type // empty')
[ -n "$expected" ] && [ "$(tr -d '[:space:]"' < /tmp/exam/network/plugin.txt)" = "$expected" ]
