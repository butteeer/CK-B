#!/bin/bash
# One projected volume holds both sources

pod=$(kubectl get pod reader -n combined -o json) || exit 1
jq -e '[.spec.volumes[] | select(.projected) | .projected.sources | select(any(.configMap.name == "app-settings") and any(.secret.name == "app-login"))] | length == 1' <<< "$pod"
