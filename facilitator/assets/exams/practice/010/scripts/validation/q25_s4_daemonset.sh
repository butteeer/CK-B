#!/bin/bash
# The DaemonSet is the one that installs the plugin

. "$(dirname "$0")/../vm.sh"
# It writes the configuration to this folder of the nodes
expected=$(k get daemonsets -A -o json | jq -r '
  .items[] | select(any(.spec.template.spec.volumes[]?; .hostPath.path // "" | test("^/etc/cni/net.d/?$")))
  | "\(.metadata.namespace)/\(.metadata.name)"')
[ -n "$expected" ] && [ "$(tr -d '[:space:]' < /tmp/exam/network/daemonset.txt)" = "$expected" ]
