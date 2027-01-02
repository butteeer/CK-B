#!/bin/bash
# worker2 is a ready node of this cluster and starts Pods

. "$(dirname "$0")/../vm.sh"
# The node with this name is really this machine
joined() {
  local id
  id=$(on worker2 <<< 'cat /etc/machine-id')
  [ -n "$id" ] && [ "$(k get node worker2 -o jsonpath='{.status.nodeInfo.machineID}')" = "$id" ]
}
joined && within 90 ready worker2 || exit 1
test_pod worker2
