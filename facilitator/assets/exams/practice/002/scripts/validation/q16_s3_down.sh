#!/bin/bash
# It scales down slowly

hpa=$(kubectl get hpa.v2.autoscaling tickets -n tickets -o json) || exit 1
jq -e '.spec.behavior.scaleDown | .stabilizationWindowSeconds == 600 and (.policies | length) == 1 and .policies[0].type == "Pods" and .policies[0].value == 1 and .policies[0].periodSeconds == 60' <<< "$hpa"
