#!/bin/bash
# It is no longer part of the Deployment and the Service

pod=$(kubectl get pod "$(cat /tmp/exam/.compromised)" -n portal -o json) || exit 1
jq -e '.metadata.labels.quarantine == "true" and .metadata.ownerReferences == null' <<< "$pod" || exit 1
slices=$(kubectl get endpointslices -n portal -l kubernetes.io/service-name=portal -o json) || exit 1
jq -e --arg pod "$(cat /tmp/exam/.compromised)" '[.items[].endpoints[]? | select(.conditions.ready) | .targetRef.name] | length == 3 and index($pod) == null' <<< "$slices"
