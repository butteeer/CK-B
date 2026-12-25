#!/bin/bash
# Three Pods are ready

[ "$(kubectl get deployment webshop -n webshop -o jsonpath='{.spec.replicas} {.status.readyReplicas} {.status.updatedReplicas}')" = "3 3 3" ]
