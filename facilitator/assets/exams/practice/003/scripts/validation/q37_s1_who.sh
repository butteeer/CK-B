#!/bin/bash
# Only payments may connect to ledger

policy=$(kubectl get ciliumnetworkpolicies.cilium.io ledger -n mesh-bank -o json) || exit 1
jq -e '.spec | .endpointSelector.matchLabels == {"app": "ledger"} and (.ingress | length) == 1 and .ingress[0].fromEndpoints == [{"matchLabels": {"app": "payments"}}]' <<< "$policy"
