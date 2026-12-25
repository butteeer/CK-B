#!/bin/bash
# A Pod runs on every node, and the taint is still there

kubectl get nodes -o json | jq -e 'any(.items[].spec.taints[]?; .key == "dedicated" and .effect == "NoSchedule")' > /dev/null || exit 1
nodes=$(kubectl get nodes --no-headers | wc -l)
[ "$(kubectl get daemonset node-agent -n agents -o jsonpath='{.status.numberReady}')" = "$nodes" ]
