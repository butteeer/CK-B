#!/bin/bash
# Changes to Pods and everything else are logged as asked

policy=$(kubectl annotate --local -f /tmp/exam/audit/policy.yaml -o json checked=yes) || exit 1
jq -e '.rules[2].level == "RequestResponse" and (.rules[2].verbs | sort) == ["create", "delete", "patch", "update"]
  and [.rules[2].resources[] | select((.group // "") == "") | .resources[]] == ["pods"]
  and .rules[3].level == "Metadata" and (.rules[3] | has("resources") or has("verbs") or has("users") or has("namespaces") | not)' <<< "$policy"
