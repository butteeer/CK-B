#!/bin/bash
# The Deployment keeps its rules and tolerates the taint

deployment=$(kubectl get deployment cache -n cache -o json) || exit 1
jq -e '.spec.template.spec | .nodeSelector == {"memory": "large"} and .affinity.podAntiAffinity.requiredDuringSchedulingIgnoredDuringExecution[0].topologyKey == "kubernetes.io/hostname"
  and any(.tolerations[]?; .key == "reserved" and (.operator == "Exists" or .value == "database") and (.effect == null or .effect == "NoSchedule"))' <<< "$deployment"
