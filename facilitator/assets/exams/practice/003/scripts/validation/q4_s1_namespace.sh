#!/bin/bash
# The Pod runs while the namespace still enforces restricted

[ "$(kubectl get namespace vault -o jsonpath='{.metadata.labels.pod-security\.kubernetes\.io/enforce}')" = "restricted" ] || exit 1
[ "$(kubectl get deployment signer -n vault -o jsonpath='{.status.readyReplicas}')" = "1" ]
