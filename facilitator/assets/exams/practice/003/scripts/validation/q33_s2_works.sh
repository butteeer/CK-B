#!/bin/bash
# The application is reachable through its Service

deployment=$(kubectl get deployment feedback -n feedback -o json) || exit 1
jq -e '.status.readyReplicas == 1 and .status.updatedReplicas == 1 and (.spec.template.spec.containers[0].securityContext | .readOnlyRootFilesystem == true and .privileged != true)' <<< "$deployment" || exit 1
kubectl exec client -n feedback -- wget -T 2 -qO- http://feedback 2> /dev/null | grep -qx 'Tell us what you think'
