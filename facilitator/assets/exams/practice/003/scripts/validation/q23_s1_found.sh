#!/bin/bash
# The right Pod is in quarantine and still running

[ "$(kubectl get pods -n portal -l quarantine=true -o jsonpath='{.items[*].metadata.name} {.items[*].status.phase}')" = "$(cat /tmp/exam/.compromised) Running" ] || exit 1
kubectl exec -n portal "$(cat /tmp/exam/.compromised)" -- ps 2> /dev/null | grep -q '[k]workerd'
