#!/bin/bash
# All three Pods run with the constraint

kubectl rollout status deployment web -n spread --timeout=20s || exit 1
[ "$(kubectl get deployment web -n spread -o jsonpath='{.status.readyReplicas}')" = "3" ] || exit 1
object=$(kubectl get deployment web -n spread -o json) || exit 1
jq -e '.spec.template.spec.topologySpreadConstraints | length > 0' <<< "$object"
