#!/bin/bash
# The namespace refuses Pods that violate baseline

[ "$(kubectl get namespace legacy -o jsonpath='{.metadata.labels.pod-security\.kubernetes\.io/enforce}')" = baseline ] || exit 1
kubectl run check -n legacy --image=busybox:1.36 --dry-run=server > /dev/null || exit 1
! kubectl run check -n legacy --image=busybox:1.36 --dry-run=server --overrides='{"spec":{"hostPID":true}}' > /dev/null 2>&1
