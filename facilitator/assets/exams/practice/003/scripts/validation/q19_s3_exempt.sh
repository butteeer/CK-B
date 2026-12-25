#!/bin/bash
# Only kube-system is exempt

config=$(kubectl annotate --local -f /tmp/exam/pod-security/admission.yaml -o json checked=yes) || exit 1
jq -e '.plugins[0].configuration.exemptions | .namespaces == ["kube-system"] and (.usernames // []) == [] and (.runtimeClasses // []) == []' <<< "$config"
