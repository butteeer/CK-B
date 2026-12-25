#!/bin/bash
# Deployment shop-v1 is scaled to 4 replicas

[ "$(kubectl get deployment shop-v1 -n canary -o jsonpath='{.spec.replicas}')" = "4" ]
