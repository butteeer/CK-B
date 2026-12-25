#!/bin/bash
# Three Pods are ready

[ "$(kubectl get deployment render -n render -o jsonpath='{.spec.replicas} {.status.readyReplicas}')" = "3 3" ]
