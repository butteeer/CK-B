#!/bin/bash
# New Secrets are encrypted with key-2026

config=$(kubectl annotate --local -f /tmp/exam/encryption/config.yaml -o json checked=yes) || exit 1
jq -e '.kind == "EncryptionConfiguration" and .resources[0].providers[0].aescbc.keys[0].name == "key-2026"' <<< "$config" || exit 1
key=$(jq -r '.resources[0].providers[0].aescbc.keys[0].secret' <<< "$config")
[ "$key" != "$(cat /tmp/exam/.old-key)" ] && [ "$(base64 -d <<< "$key" 2> /dev/null | wc -c)" = 32 ]
