#!/bin/bash
# The policy applies to all outgoing traffic of the namespace

policy=$(kubectl get networkpolicy orders-only -n shopfront -o json) || exit 1
jq -e '.spec.podSelector == {} and .spec.policyTypes == ["Egress"]' <<< "$policy"
