#!/bin/bash
# Validate that a NetworkPolicy lets web talk to api, and one lets api talk to db. Their names are free.
set -e

POLICIES=$(kubectl get networkpolicy -n network -o json)

check_egress() {
    local from=$1 to=$2
    if ! jq -e --arg from "$from" --arg to "$to" '
        def selects($app): .matchLabels.app == $app or
            any(.matchExpressions[]?; .key == "app" and .operator == "In" and .values == [$app]);
        any(.items[]; (.spec.podSelector | selects($from)) and
            any(.spec.egress[]?.to[]?; .podSelector != null and (.podSelector | selects($to))))' <<< "$POLICIES" > /dev/null; then
        echo "❌ No NetworkPolicy for app=$from allows egress to app=$to"
        exit 1
    fi
}

check_egress web api
check_egress api db

echo "✅ NetworkPolicies validation successful"
exit 0
