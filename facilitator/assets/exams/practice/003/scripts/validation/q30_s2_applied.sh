#!/bin/bash
# The genuine version is running

deployment=$(kubectl get deployment notes -n release -o json) || exit 1
jq -e --arg version "$(cat /tmp/exam/.genuine)" '.metadata.labels.version == $version and .spec.template.metadata.labels.version == $version and .spec.template.spec.containers[0].env[0].value == "https://updates.notes.example" and .status.readyReplicas == 1' <<< "$deployment"
