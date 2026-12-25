#!/bin/bash
# The policy has one rule with one selector

policy=$(kubectl get networkpolicy ledger-access -n billing -o json) || exit 1
jq -e '.spec | .podSelector.matchLabels == {"app": "ledger"} and (.policyTypes | index("Ingress"))
  and (.ingress | length) == 1 and (.ingress[0].from | length) == 1 and (.ingress[0].from[0] | has("podSelector"))' <<< "$policy"
