#!/bin/bash
# No token for joining is valid for more than two hours

. "$(dirname "$0")/../vm.sh"
# The node with this name is really this machine
joined() {
  local id
  id=$(on worker2 <<< 'cat /etc/machine-id')
  [ -n "$id" ] && [ "$(k get node worker2 -o jsonpath='{.status.nodeInfo.machineID}')" = "$id" ]
}
joined && within 90 ready worker2 || exit 1
tokens=$(k get secrets -n kube-system --field-selector type=bootstrap.kubernetes.io/token -o json) || exit 1
has '[.items[] | (.data.expiration // "" | @base64d) as $until | $until != "" and ($until | fromdateiso8601) < now + 7260] | all' <<< "$tokens"
