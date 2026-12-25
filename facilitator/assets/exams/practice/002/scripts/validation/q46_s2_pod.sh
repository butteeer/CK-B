#!/bin/bash
# The Pod is still the same one

[ -s /tmp/exam/debug/code.txt ] || exit 1
[ "$(kubectl get pod clock -n minimal -o jsonpath='{.metadata.uid} {.status.containerStatuses[0].restartCount}')" = "$(cat /tmp/exam/.clock-uid) 0" ]
