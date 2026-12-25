#!/bin/bash
# The account is no longer an administrator, other bindings are untouched

kubectl get clusterrolebinding nightly-report > /dev/null 2>&1 && exit 1
kubectl get clusterrolebinding metrics-node-reader builder-discovery cluster-admin > /dev/null || exit 1
kubectl auth can-i '*' '*' -A --as=system:serviceaccount:dev:reporter > /dev/null 2>&1 && exit 1
exit 0
