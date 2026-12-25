#!/bin/bash
# The application is ready and was not restarted

deployment=$(kubectl get deployment importer -n slowstart -o json) || exit 1
jq -e '.status.readyReplicas == 1 and .status.updatedReplicas == 1 and (.spec.template.spec.containers[0].livenessProbe | .httpGet.path == "/health" and .periodSeconds == 5 and .failureThreshold == 2 and (.initialDelaySeconds // 0) == 0)' <<< "$deployment" || exit 1
pods=$(kubectl get pods -n slowstart -l app=importer -o json) || exit 1
jq -e 'any(.items[]; .status.containerStatuses[0].ready and .status.containerStatuses[0].restartCount == 0)' <<< "$pods"
