#!/bin/bash
# Secrets with the old key can be read

config=$(kubectl annotate --local -f /tmp/exam/encryption/config.yaml -o json checked=yes) || exit 1
jq -e '.resources[0].providers[0].aescbc.keys[0].name == "key-2026"' <<< "$config" || exit 1
jq -e --arg old "$(cat /tmp/exam/.old-key)" 'any(.resources[0].providers[].aescbc.keys[]?; .name == "key-2025" and .secret == $old)' <<< "$config"
