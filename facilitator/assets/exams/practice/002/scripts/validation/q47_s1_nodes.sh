#!/bin/bash
# The nodes and their versions are correct

expected=$(kubectl get nodes -o json | jq -r '.items[] | "\(.metadata.name) \(.status.nodeInfo.kubeletVersion)"' | sort); [ -n "$expected" ] || exit 1
[ "$(sed 's/[[:space:]]\+/ /g; s/ $//' /tmp/exam/facts/nodes.txt)" = "$expected" ]
