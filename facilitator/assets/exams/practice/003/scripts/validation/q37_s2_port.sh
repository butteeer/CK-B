#!/bin/bash
# Only the port 8443 is open

policy=$(kubectl get ciliumnetworkpolicies.cilium.io ledger -n mesh-bank -o json) || exit 1
jq -e '.spec.ingress | length == 1 and (.[0].toPorts | map(.ports[])) == [{"port": "8443", "protocol": "TCP"}]' <<< "$policy"
