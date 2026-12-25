#!/bin/bash
# It aims for 60 percent CPU

hpa=$(kubectl get hpa.v2.autoscaling tickets -n tickets -o json) || exit 1
jq -e '.spec.metrics | length == 1 and .[0].resource.name == "cpu" and .[0].resource.target.averageUtilization == 60' <<< "$hpa"
