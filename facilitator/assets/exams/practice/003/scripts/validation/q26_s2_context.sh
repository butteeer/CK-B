#!/bin/bash
# The container has no special privileges

deployment=$(kubectl get deployment inventory -n agents -o json) || exit 1
jq -e '.spec.template.spec as $pod | $pod.containers[0].securityContext | .allowPrivilegeEscalation == false and .capabilities.drop == ["ALL"] and (.capabilities.add // []) == [] and (.runAsUser // $pod.securityContext.runAsUser) == 10001' <<< "$deployment"
