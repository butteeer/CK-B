#!/bin/bash
# Question 32: Update the images with a known hole

mkdir -p /tmp/exam/trivy
kubectl create namespace storefront
images=($(printf '%s\n' nginx:1.20.0-alpine nginx:1.20.1-alpine nginx:1.21.0-alpine | shuf)); i=0
for name in cart checkout reviews; do
  kubectl create deployment $name -n storefront --image=${images[$i]}
  [ ${images[$i]} = nginx:1.20.1-alpine ] || echo $name >> /tmp/exam/.affected
  i=$((i + 1))
done
