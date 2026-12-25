#!/bin/bash
# It scales the Deployment between 2 and 6 Pods

hpa=$(kubectl get hpa.v2.autoscaling tickets -n tickets -o json) || exit 1
jq -e '.spec.scaleTargetRef.kind == "Deployment" and .spec.scaleTargetRef.name == "tickets" and .spec.minReplicas == 2 and .spec.maxReplicas == 6' <<< "$hpa"
