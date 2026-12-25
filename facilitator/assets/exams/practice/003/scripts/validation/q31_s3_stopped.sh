#!/bin/bash
# Only the affected Deployment is scaled to 0

deployments=$(kubectl get deployments -n catalog -o json) || exit 1
jq -e --arg affected "$(cat /tmp/exam/.affected)" '(.items | length) == 3 and all(.items[]; .spec.replicas == (if .metadata.name == $affected then 0 else 1 end))' <<< "$deployments"
