#!/bin/bash
# Only the taint of the reserved node is tolerated

object=$(kubectl get daemonset node-agent -n agents -o json) || exit 1
jq -e '.spec.template.spec.tolerations // [] | length == 1 and .[0].key == "dedicated" and (.[0].operator == "Exists" or .[0].value == "database") and (.[0].effect == "NoSchedule" or .[0].effect == null)' <<< "$object"
