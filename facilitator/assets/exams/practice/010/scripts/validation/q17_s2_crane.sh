#!/bin/bash
# The Deployment crane was kept, and its Pod runs

. "$(dirname "$0")/../vm.sh"
running() { [ "$(k get deployment crane -n harbour -o jsonpath='{.metadata.uid} {.status.readyReplicas}')" = "$(cat /tmp/exam/.crane) 1" ]; }
[ -s /tmp/exam/.crane ] && within 15 running
