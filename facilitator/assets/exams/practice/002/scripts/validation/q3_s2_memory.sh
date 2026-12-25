#!/bin/bash
# Memory request and limit are set

[ "$(kubectl get deployment importer -n imports -o jsonpath='{.spec.template.spec.containers[0].resources.requests.memory} {.spec.template.spec.containers[0].resources.limits.memory}')" = "64Mi 128Mi" ]
