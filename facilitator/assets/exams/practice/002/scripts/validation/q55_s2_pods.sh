#!/bin/bash
# The Deployment has three ready Pods

[ "$(kubectl get deployment harbor -n harbor -o jsonpath='{.spec.replicas} {.status.readyReplicas}')" = "3 3" ]
