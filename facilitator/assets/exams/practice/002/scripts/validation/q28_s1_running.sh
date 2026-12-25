#!/bin/bash
# Both Pods run on different nodes with a lot of memory

pods=$(kubectl get pods -n cache -l app=cache --field-selector status.phase=Running -o json) || exit 1
[ "$(jq -r '[.items[] | select(.metadata.deletionTimestamp == null) | .spec.nodeName] | unique | join(" ")' <<< "$pods")" = "k3d-cluster-agent-0 k3d-cluster-agent-1" ]
