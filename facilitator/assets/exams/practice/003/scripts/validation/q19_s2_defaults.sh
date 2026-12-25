#!/bin/bash
# The defaults are correct

config=$(kubectl annotate --local -f /tmp/exam/pod-security/admission.yaml -o json checked=yes) || exit 1
jq -e '.plugins[0].configuration.defaults | .enforce == "baseline" and .warn == "restricted" and .audit == "restricted" and all(."enforce-version", ."warn-version", ."audit-version"; . == "latest")' <<< "$config"
