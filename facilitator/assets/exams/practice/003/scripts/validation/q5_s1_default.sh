#!/bin/bash
# The default token is not mounted

[ "$(kubectl get pod caller -n tokens -o jsonpath='{.spec.serviceAccountName} {.status.phase}')" = "caller Running" ] || exit 1
kubectl exec caller -n tokens -- sh -c '[ ! -e /var/run/secrets/kubernetes.io/serviceaccount/token ]'
