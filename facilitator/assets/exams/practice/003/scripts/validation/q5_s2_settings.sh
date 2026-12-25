#!/bin/bash
# The token expires after 600 seconds

pod=$(kubectl get pod caller -n tokens -o json) || exit 1
jq -e '[.spec.volumes[].projected.sources[]?.serviceAccountToken | select(. != null)] | length == 1 and .[0].expirationSeconds == 600 and .[0].audience == "https://vault.example"' <<< "$pod"
