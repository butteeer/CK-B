#!/bin/bash
# Question 31: Find an image with a vulnerable library

mkdir -p /tmp/exam/sbom
kubectl create namespace catalog
images=($(printf '%s\n' nginx:1.27-alpine nginx:1.27-alpine-slim nginxinc/nginx-unprivileged:1.27-alpine-slim | shuf)); i=0
for name in covers prices search; do
  kubectl create deployment $name -n catalog --image=${images[$i]}
  [ ${images[$i]} = nginx:1.27-alpine ] && echo $name > /tmp/exam/.affected
  i=$((i + 1))
done
