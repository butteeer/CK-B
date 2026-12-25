#!/bin/bash
# Only the right Deployment is stopped

bad=$(cat /tmp/exam/.bad-deployment)
deployments=$(kubectl get deployments -n thumbnails -o json) || exit 1
jq -e --arg bad "$bad" '(.items | length) == 3 and all(.items[]; .spec.replicas == (if .metadata.name == $bad then 0 else 1 end))' <<< "$deployments"
