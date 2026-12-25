#!/bin/bash
# Both Pods of checkout run on other nodes

[ "$(kubectl get node k3d-cluster-agent-1 -o jsonpath='{.spec.unschedulable}')" = true ] || exit 1
[ "$(kubectl get deployment checkout -n checkout -o jsonpath='{.spec.replicas} {.status.readyReplicas}')" = "2 2" ]
