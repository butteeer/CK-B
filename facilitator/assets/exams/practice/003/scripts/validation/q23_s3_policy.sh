#!/bin/bash
# The NetworkPolicy cuts it off

policy=$(kubectl get networkpolicy quarantine -n portal -o json) || exit 1
jq -e '.spec.podSelector == {"matchLabels": {"quarantine": "true"}} and (.spec.policyTypes | sort) == ["Egress", "Ingress"] and (.spec.ingress // []) == [] and (.spec.egress // []) == []' <<< "$policy"
