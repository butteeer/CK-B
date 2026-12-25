#!/bin/bash
# The container uses the profile

deployment=$(kubectl get deployment converter -n converter -o json) || exit 1
jq -e '.spec.template.spec | (.containers[0].securityContext.seccompProfile // .securityContext.seccompProfile) | .type == "Localhost" and .localhostProfile == "profiles/converter.json"' <<< "$deployment"
