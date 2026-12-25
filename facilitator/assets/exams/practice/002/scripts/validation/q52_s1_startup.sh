#!/bin/bash
# The startup probe allows 60 seconds

deployment=$(kubectl get deployment importer -n slowstart -o json) || exit 1
jq -e '.spec.template.spec.containers[0].startupProbe | .httpGet.path == "/health" and .httpGet.port == 8080 and ((.initialDelaySeconds // 0) + .periodSeconds * .failureThreshold) >= 55 and ((.initialDelaySeconds // 0) + .periodSeconds * .failureThreshold) <= 70' <<< "$deployment"
