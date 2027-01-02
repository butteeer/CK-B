#!/bin/bash
# The container runtime is correct

. "$(dirname "$0")/../vm.sh"
expected=$(k get node worker1 -o jsonpath='{.status.nodeInfo.containerRuntimeVersion}')
[ -n "$expected" ] && [ "$(tr -d '[:space:]' < /tmp/exam/network/runtime.txt)" = "$expected" ]
