#!/bin/bash
# Image and memory request are unchanged

[ "$(kubectl get deployment reports -n reports -o jsonpath='{.spec.template.spec.containers[0].image} {.spec.template.spec.containers[0].resources.requests.memory}')" = "nginx:1.27-alpine 64Mi" ] || exit 1
# Only counts once the Pod runs, otherwise an untouched question would score
[ "$(kubectl get deployment reports -n reports -o jsonpath='{.status.readyReplicas}')" = "1" ]
