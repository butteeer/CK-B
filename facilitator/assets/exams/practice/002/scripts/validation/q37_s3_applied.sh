#!/bin/bash
# Three Pods with the new image are ready

deployment=$(kubectl get deployment web -n web-production -o json) || exit 1
jq -e '.status.readyReplicas == 3 and .status.updatedReplicas == 3 and .spec.template.spec.containers[0].image == "nginx:1.27-alpine"' <<< "$deployment" || exit 1
kubectl get service web -n web-production > /dev/null
