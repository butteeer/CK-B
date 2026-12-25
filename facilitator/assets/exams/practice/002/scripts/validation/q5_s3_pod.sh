#!/bin/bash
# The Pod runs with the bound claim

[ "$(kubectl get pvc cache -n edge -o jsonpath='{.status.phase} {.spec.volumeName}')" = "Bound node-disk-1" ] || exit 1
pod=$(kubectl get pod cache -n edge -o json) || exit 1
jq -e '.status.phase == "Running" and any(.spec.containers[0].volumeMounts[]; .mountPath == "/cache") and any(.spec.volumes[]; .persistentVolumeClaim.claimName == "cache")' <<< "$pod"
