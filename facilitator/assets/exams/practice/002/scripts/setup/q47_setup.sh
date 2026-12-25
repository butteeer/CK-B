#!/bin/bash
# Question 47: Write down facts about the cluster

mkdir -p /tmp/exam/facts
kubectl create namespace gallery
i=0
for pod in $(printf '%s\n' maple cedar birch willow aspen | shuf); do
  images=(registry.k8s.io/pause:3.9 busybox:1.36 registry.k8s.io/pause:3.9 nginx:1.27-alpine busybox:1.36)
  kubectl run $pod -n gallery --image=${images[$i]} --restart=Never -- sleep 86400
  i=$((i + 1)); sleep 1.1
done
