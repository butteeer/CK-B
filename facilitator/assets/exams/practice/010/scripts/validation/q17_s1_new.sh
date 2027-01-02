#!/bin/bash
# New Deployments get their Pods

. "$(dirname "$0")/../vm.sh"
name=check-$RANDOM$RANDOM
trap 'k delete deployment "$name" -n default > /dev/null 2>&1' EXIT
on cp1 <<< 'curl -sk -m 5 -o /dev/null https://127.0.0.1:10257/healthz' || exit 1
k create deployment "$name" -n default --image=nginx:1.27-alpine > /dev/null || exit 1
running() { [ "$(k get deployment "$name" -n default -o jsonpath='{.status.readyReplicas}')" = 1 ]; }
within 60 running
