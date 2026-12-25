#!/bin/bash
# Contents of Secrets and ConfigMaps are never logged

policy=$(kubectl annotate --local -f /tmp/exam/audit/policy.yaml -o json checked=yes) || exit 1
jq -e '.rules[0].level == "None" and .rules[0].users == ["system:kube-proxy"] and .rules[0].verbs == ["watch"]
  and .rules[1].level == "Metadata" and .rules[1].verbs == null and ([.rules[1].resources[] | select((.group // "") == "") | .resources[]] | sort) == ["configmaps", "secrets"]' <<< "$policy"
