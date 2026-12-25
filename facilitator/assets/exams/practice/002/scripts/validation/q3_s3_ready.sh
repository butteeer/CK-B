#!/bin/bash
# The new Pod keeps running

[ "$(kubectl get deployment importer -n imports -o jsonpath='{.spec.template.spec.containers[0].resources.limits.memory}')" = "128Mi" ] || exit 1
kubectl rollout status deployment importer -n imports --timeout=30s
