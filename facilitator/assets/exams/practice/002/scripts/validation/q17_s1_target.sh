#!/bin/bash
# The autoscaler points to the Deployment

hpa=$(kubectl get hpa.v2.autoscaling thumbnails -n media -o json) || exit 1
jq -e '.spec.scaleTargetRef.name == "thumbnails" and .spec.minReplicas == 2 and .spec.maxReplicas == 5 and .spec.metrics[0].resource.target.averageUtilization == 70' <<< "$hpa"
