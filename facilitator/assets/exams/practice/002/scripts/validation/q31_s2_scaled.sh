#!/bin/bash
# Only its Deployment is scaled to 0

hungry=worker-$(cat /tmp/exam/.hungry-worker)
deployments=$(kubectl get deployments -n workers -o json) || exit 1
jq -e --arg hungry "$hungry" '(.items | length) == 4 and all(.items[]; .spec.replicas == (if .metadata.name == $hungry then 0 else 1 end))' <<< "$deployments"
