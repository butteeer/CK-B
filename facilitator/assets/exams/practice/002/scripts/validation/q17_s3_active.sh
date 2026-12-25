#!/bin/bash
# The autoscaler reads the CPU usage and has scaled the Deployment

hpa=$(kubectl get hpa.v2.autoscaling thumbnails -n media -o json) || exit 1
jq -e 'any(.status.conditions[]?; .type == "ScalingActive" and .status == "True") and .status.currentReplicas >= 2' <<< "$hpa"
