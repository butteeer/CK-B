#!/bin/bash
# Each Pod has an equal share as request and limit

[ "$(kubectl get deployment render -n render -o jsonpath='{.spec.template.spec.containers[0].resources.requests.memory} {.spec.template.spec.containers[0].resources.limits.memory}')" = "128Mi 128Mi" ]
