#!/bin/bash
# The file is an audit policy with 4 rules

policy=$(kubectl annotate --local -f /tmp/exam/audit/policy.yaml -o json checked=yes) || exit 1
jq -e '.kind == "Policy" and .apiVersion == "audit.k8s.io/v1" and (.rules | length) == 4' <<< "$policy"
