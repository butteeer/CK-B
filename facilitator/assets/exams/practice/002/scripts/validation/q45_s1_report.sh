#!/bin/bash
# The Pod report is running and is otherwise the same

pod=$(kubectl get pod report -n night -o json) || exit 1
jq -e '.status.phase == "Running" and .spec.schedulerName == "default-scheduler" and .metadata.labels.app == "report" and .metadata.labels.team == "finance" and .spec.containers[0].image == "busybox:1.36" and .spec.containers[0].command == ["sleep", "86400"]' <<< "$pod"
