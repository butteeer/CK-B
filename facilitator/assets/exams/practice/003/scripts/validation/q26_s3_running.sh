#!/bin/bash
# It still does its work

deployment=$(kubectl get deployment inventory -n agents -o json) || exit 1
jq -e '.status.readyReplicas == 1 and .status.updatedReplicas == 1 and .status.replicas == 1 and .spec.template.spec.containers[0].image == "busybox:1.36" and (.spec.template.spec.hostPID | not)' <<< "$deployment" || exit 1
kubectl logs deployment/inventory -n agents | grep -q 'list sent'
