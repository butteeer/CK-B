#!/bin/bash
# The account can read Pods in dev only

can() { kubectl auth can-i "$1" "$2" -n "$3" --as=system:serviceaccount:dev:reporter > /dev/null 2>&1; }
[ "$(kubectl get rolebinding dev-view -n dev -o jsonpath='{.roleRef.kind}/{.roleRef.name}')" = "ClusterRole/view" ] || exit 1
can list pods dev || exit 1
can list pods default && exit 1
can delete pods dev && exit 1
exit 0
