#!/bin/bash
# Only DaemonSet Pods are left on the node

node=$(kubectl get nodes -l maintenance=planned -o jsonpath='{.items[0].metadata.name}')
[ -n "$node" ] || exit 1
[ "$(kubectl get pods -A --field-selector "spec.nodeName=$node,status.phase=Running" -o json | jq '[.items[] | select(any(.metadata.ownerReferences[]?; .kind == "DaemonSet") | not)] | length')" = "0" ]
