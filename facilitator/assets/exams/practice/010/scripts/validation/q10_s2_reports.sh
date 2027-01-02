#!/bin/bash
# The Pods of reports are filtered without a setting of their own

. "$(dirname "$0")/../vm.sh"
k get deployment reports -n legacy -o json | has '
  .spec.replicas > 0 and ([.spec.template.spec | .. | .seccompProfile? // empty] | length == 0)' || exit 1
timeout 60 kubectl rollout status deployment reports -n legacy --timeout=50s > /dev/null || exit 1
pods=$(pods_of legacy reports) || exit 1
for pod in $pods; do
  k exec "$pod" -n legacy -- grep -qE '^Seccomp:[[:space:]]*2$' /proc/1/status || exit 1
done
