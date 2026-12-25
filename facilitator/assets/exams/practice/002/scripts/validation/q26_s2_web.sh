#!/bin/bash
# shop-web is ready and still has a readiness probe

deployment=$(kubectl get deployment shop-web -n shop -o json) || exit 1
jq -e '.status.readyReplicas == 2 and .status.updatedReplicas == 2 and .spec.template.spec.containers[0].readinessProbe.httpGet.path == "/"' <<< "$deployment"
