#!/bin/bash
# Quota and default requests apply in both namespaces

for team in team-red team-blue; do
  quota=$(kubectl get resourcequota team -n $team -o json) || exit 1
  jq -e '.spec.hard | (."requests.cpu" // .cpu) == "2" and (."requests.memory" // .memory) == "2Gi" and (.pods // ."count/pods") == "10"' <<< "$quota" || exit 1
  kubectl get limitrange team -n $team > /dev/null || exit 1
  pod=$(kubectl run check -n $team --image=busybox:1.36 --dry-run=server -o json) || exit 1
  jq -e '.spec.containers[0].resources.requests == {"cpu": "50m", "memory": "64Mi"}' <<< "$pod" || exit 1
done
