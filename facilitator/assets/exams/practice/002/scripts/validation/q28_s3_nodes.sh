#!/bin/bash
# The nodes are unchanged

[ "$(kubectl get nodes -l memory=large -o name | wc -l)" = 2 ] || exit 1
[ "$(kubectl get node k3d-cluster-agent-1 -o jsonpath='{.spec.taints[?(@.key=="reserved")].value}')" = database ] || exit 1
[ "$(kubectl get deployment cache -n cache -o jsonpath='{.status.readyReplicas}')" = 2 ]
