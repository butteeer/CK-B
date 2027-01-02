#!/bin/bash
# The Pods on worker2 use the network of the cluster

. "$(dirname "$0")/../vm.sh"
ready_pods() { [ "$(k get deployment courier -n parcels -o jsonpath='{.status.readyReplicas}')" = 2 ]; }
within 5 ready_pods && test_pod worker2 || exit 1
# Another node reaches the Pod only through the network of the cluster
address=$(k get pod "$pod" -n default -o jsonpath='{.status.podIP}')
[ -n "$address" ] && on cp1 <<< "ping -c 2 -W 3 $address > /dev/null"
