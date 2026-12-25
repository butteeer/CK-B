#!/bin/bash
# The previous version runs with 3 replicas

[ "$(kubectl get deployment portal -n release -o jsonpath='{.spec.template.spec.containers[0].image}')" = "nginx:1.27-alpine" ] || exit 1
[ "$(kubectl get deployment portal -n release -o jsonpath='{.status.updatedReplicas} {.status.readyReplicas}')" = "3 3" ]
