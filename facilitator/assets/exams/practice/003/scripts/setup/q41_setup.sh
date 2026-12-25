#!/bin/bash
# Question 41: Forbid shells in production

for stage in prod test; do
kubectl create namespace bakery-$stage
kubectl run oven -n bakery-$stage --image=busybox:1.36 -- sh -c 'echo "oven is hot"; exec sleep 86400'
done
kubectl label namespace bakery-prod stage=production; kubectl label namespace bakery-test stage=test
kubectl wait pod oven -n bakery-prod --for=condition=Ready --timeout=60s; kubectl wait pod oven -n bakery-test --for=condition=Ready --timeout=60s
