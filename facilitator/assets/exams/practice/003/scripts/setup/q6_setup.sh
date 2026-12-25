#!/bin/bash
# Question 6: Find the account with too much power

mkdir -p /tmp/exam/admin
kubectl create namespace dev
for name in builder deployer metrics reporter; do kubectl create serviceaccount $name -n dev; done
kubectl create clusterrolebinding metrics-node-reader --clusterrole=system:node-reader-extra --serviceaccount=dev:metrics
kubectl create clusterrolebinding nightly-report --clusterrole=cluster-admin --serviceaccount=dev:reporter
kubectl create clusterrolebinding builder-discovery --clusterrole=system:discovery --serviceaccount=dev:builder
