#!/bin/bash
# The api Deployment runs 4 replicas elsewhere

node=$(kubectl get nodes -l maintenance=planned -o jsonpath='{.items[0].metadata.name}')
[ -n "$node" ] || exit 1
kubectl rollout status deployment api -n maintenance --timeout=20s || exit 1
[ "$(kubectl get pods -n maintenance -l app=api --field-selector "spec.nodeName!=$node,status.phase=Running" --no-headers | wc -l)" = "4" ]
