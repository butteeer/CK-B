#!/bin/bash
# Deployment shop-v2 runs the new image

[ "$(kubectl get deployment shop-v2 -n canary -o jsonpath='{.spec.template.spec.containers[0].image} {.status.readyReplicas}')" = "nginx:1.28-alpine 1" ]
