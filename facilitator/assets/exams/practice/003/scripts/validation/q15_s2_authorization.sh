#!/bin/bash
# The API server decides what users may do

config=$(kubectl annotate --local -f /tmp/exam/kubelet/config.yaml -o json checked=yes) || exit 1
jq -e '.authorization.mode == "Webhook"' <<< "$config"
