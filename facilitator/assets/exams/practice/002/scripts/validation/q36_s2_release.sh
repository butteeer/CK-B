#!/bin/bash
# The release runs two Pods

[ "$(helm status reports -n reports -o json | jq -r .info.status)" = deployed ] || exit 1
[ "$(kubectl get deployment reports -n reports -o jsonpath='{.spec.replicas} {.status.readyReplicas}')" = "2 2" ]
