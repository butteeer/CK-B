#!/bin/bash
# The old token is invalid, and the ServiceAccount is still the same

[ "$(kubectl get serviceaccount deployer -n deploy-bot -o jsonpath='{.metadata.uid}')" = "$(cat /tmp/exam/.deployer-uid)" ] || exit 1
secrets=$(kubectl get secrets -n deploy-bot -o json) || exit 1
jq -e --rawfile old /tmp/exam/.old-token '($old | length) > 100 and all(.items[]; .data.token != $old) and any(.items[]; .metadata.name == "chat-webhook")' <<< "$secrets"
