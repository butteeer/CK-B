#!/bin/bash
# The Deployment is ready with its original init container

[ "$(kubectl get deployment ledger -n startup -o jsonpath='{.status.readyReplicas}')" = "1" ] || exit 1
kubectl get deployment ledger -n startup -o jsonpath='{.spec.template.spec.initContainers[0].command[2]}' | grep -q "must be 'live'"
