#!/bin/bash
# The container sees the right values

pod=$(kubectl get pod whoami -n downward -o json) || exit 1
want=$(jq -r '"\(.metadata.name) \(.status.podIP) \(.spec.nodeName)"' <<< "$pod")
[ "$(kubectl exec whoami -n downward -- sh -c 'echo $POD_NAME $POD_IP $NODE_NAME')" = "$want" ]
