#!/bin/bash
# Limit and settings arrive in the cluster

[ "$(kubectl get deployment reports -n reports -o jsonpath='{.spec.template.spec.containers[0].resources.limits.memory}')" = "64Mi" ] || exit 1
[ "$(kubectl get configmap reports -n reports -o jsonpath='{.data.LANGUAGE} {.data.PAGE_SIZE}')" = "en 50" ]
