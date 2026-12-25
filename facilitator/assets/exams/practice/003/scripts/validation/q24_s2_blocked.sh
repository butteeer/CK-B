#!/bin/bash
# It runs and can no longer create folders

[ "$(kubectl get deployment converter -n converter -o jsonpath='{.status.readyReplicas} {.status.updatedReplicas}')" = "1 1" ] || exit 1
run() { kubectl exec deployment/converter -n converter -- "$@" > /dev/null 2>&1; }
run touch /tmp/check && ! run sh -c 'mkdir /tmp/check.$$ && rmdir /tmp/check.$$'
