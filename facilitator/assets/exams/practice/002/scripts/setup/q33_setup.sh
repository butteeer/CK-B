#!/bin/bash
# Question 33: Repair a kubeconfig file

mkdir -p /tmp/exam/kubeconfig
kubectl config view --raw --flatten --minify -o json | jq '{
  apiVersion, kind,
  clusters: [{name: "practice", cluster: (.clusters[0].cluster | .server |= sub(":[0-9]+$"; ":6444"))}],
  users: [{name: "ops-admin", user: .users[0].user}],
  contexts: [{name: "ops", context: {cluster: "practice", user: "ops-user"}}],
  "current-context": "operations"}' > /tmp/exam/kubeconfig/ops.json
kubectl config view --raw --kubeconfig=/tmp/exam/kubeconfig/ops.json -o yaml > /tmp/exam/kubeconfig/ops.yaml
rm /tmp/exam/kubeconfig/ops.json
