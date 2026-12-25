#!/bin/bash
# The container runtime is correct

expected=$(kubectl get node k3d-cluster-agent-0 -o jsonpath='{.status.nodeInfo.containerRuntimeVersion}'); [ -n "$expected" ] || exit 1
[ "$(tr -d '[:space:]' < /tmp/exam/parts/runtime.txt)" = "$expected" ]
