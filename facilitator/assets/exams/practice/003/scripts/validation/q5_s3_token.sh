#!/bin/bash
# The mounted token is only valid for vault.example

token=$(kubectl exec caller -n tokens -- cat /var/run/vault/token) || exit 1
part=$(cut -d. -f2 <<< "$token" | tr '_-' '/+')
while [ $(( ${#part} % 4 )) -ne 0 ]; do part="$part="; done
base64 -d <<< "$part" | jq -e '.aud == ["https://vault.example"] and .sub == "system:serviceaccount:tokens:caller"'
