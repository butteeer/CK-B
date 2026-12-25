#!/bin/bash
# The Pod shares nothing with the node

deployment=$(kubectl get deployment inventory -n agents -o json) || exit 1
jq -e '.spec.template.spec | (.hostNetwork or .hostPID or .hostIPC | not) and all(.volumes[]?; .hostPath == null) and all(.containers[]; .securityContext.privileged != true)' <<< "$deployment"
