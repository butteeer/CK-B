#!/bin/bash
# Both sides have to prove who they are

policy=$(kubectl get ciliumnetworkpolicies.cilium.io ledger -n mesh-bank -o json) || exit 1
jq -e '(.spec.ingress | length) > 0 and all(.spec.ingress[]; .authentication.mode == "required")' <<< "$policy"
