#!/bin/bash
# The Pods of courier run on worker2, and so do new ones

. "$(dirname "$0")/../vm.sh"
ready_pods() { [ "$(k get deployment courier -n parcels -o jsonpath='{.status.readyReplicas}')" = 2 ]; }
within 20 ready_pods && [ "$(k get pods -n parcels -l app=courier -o jsonpath='{.items[*].spec.nodeName}')" = 'worker2 worker2' ] && test_pod worker2
