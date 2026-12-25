#!/bin/bash
# The Deployment has two ready Pods

[ "$(kubectl get deployment intake -n intake -o jsonpath='{.spec.replicas} {.status.readyReplicas}')" = "2 2" ]
