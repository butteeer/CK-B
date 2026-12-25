#!/bin/bash
# The critical settings are gone, the others are unchanged

pod=$(kubectl create --dry-run=client -o json -f "/tmp/exam/kubesec/$(cat /tmp/exam/.critical).yaml") || exit 1
jq -e '.spec | (.hostPID or .hostIPC or .hostNetwork | not) and (.containers | length) == 1 and (.containers[0] | (.securityContext.capabilities.add // []) == [] and .securityContext.runAsNonRoot == true and .securityContext.runAsUser == 10001 and .resources.limits == {"cpu": "100m", "memory": "32Mi"} and .image == "registry.k8s.io/pause:3.9")' <<< "$pod"
