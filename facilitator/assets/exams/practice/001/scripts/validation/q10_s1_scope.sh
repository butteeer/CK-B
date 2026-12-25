#!/bin/bash
# The policy applies to all Pods and only to outgoing traffic

object=$(kubectl get networkpolicy dns-only -n locked-down -o json) || exit 1
jq -e '.spec.policyTypes == ["Egress"] and (.spec.podSelector == {})' <<< "$object"
