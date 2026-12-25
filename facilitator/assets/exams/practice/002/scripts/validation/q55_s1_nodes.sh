#!/bin/bash
# All three nodes accept Pods again

nodes=$(kubectl get nodes -o json) || exit 1
jq -e '(.items | length) == 3 and all(.items[]; (.spec.unschedulable // false) == false and all(.spec.taints[]?; .key != "maintenance"))' <<< "$nodes"
