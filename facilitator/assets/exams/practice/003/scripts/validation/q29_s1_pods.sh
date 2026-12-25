#!/bin/bash
# Both namespaces only accept Pods that meet baseline

for team in team-red team-blue; do
  [ "$(kubectl get namespace $team -o jsonpath='{.metadata.labels.pod-security\.kubernetes\.io/enforce}')" = baseline ] || exit 1
  kubectl run check -n $team --image=busybox:1.36 --dry-run=server --overrides='{"spec":{"hostNetwork":true}}' > /dev/null 2>&1 && exit 1
done
exit 0
