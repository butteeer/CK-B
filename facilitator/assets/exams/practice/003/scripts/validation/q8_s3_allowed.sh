#!/bin/bash
# Trusted images and other namespaces still work

kubectl get validatingadmissionpolicybinding trusted-images > /dev/null || exit 1
run() { kubectl run "check-$RANDOM" --dry-run=server "$@" > /dev/null 2>&1; }
run -n production --image=registry.k8s.io/pause:3.9 && run -n default --image=nginx:1.27-alpine
