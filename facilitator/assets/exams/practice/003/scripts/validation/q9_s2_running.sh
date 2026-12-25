#!/bin/bash
# The Pod with the digest runs

kubectl get deployment gateway -n pinned -o jsonpath='{.spec.template.spec.containers[0].image}' | grep -q '@sha256:' || exit 1
kubectl rollout status deployment gateway -n pinned --timeout=20s
