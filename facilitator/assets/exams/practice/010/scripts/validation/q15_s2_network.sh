#!/bin/bash
# Pods on worker2 use the network of the cluster

. "$(dirname "$0")/../vm.sh"
# The node with this name is really this machine
joined() {
  local id
  id=$(on worker2 <<< 'cat /etc/machine-id')
  [ -n "$id" ] && [ "$(k get node worker2 -o jsonpath='{.status.nodeInfo.machineID}')" = "$id" ]
}
joined && within 90 ready worker2 || exit 1
test_pod worker2 || exit 1
# Another node reaches the Pod only through the network of the cluster
address=$(k get pod "$pod" -n default -o jsonpath='{.status.podIP}')
reached() { on cp1 <<< "ping -c 1 -W 2 $address > /dev/null"; }
# The network of a new node needs a moment to start
[ -n "$address" ] && within 40 reached
