#!/bin/bash
# Only the port 9090 of payment is an exception

object=$(kubectl get peerauthentications.security.istio.io payment -n mesh-shop -o json) || exit 1
jq -e '.spec.selector.matchLabels == {"app": "payment"} and .spec.mtls.mode == "STRICT" and .spec.portLevelMtls == {"9090": {"mode": "PERMISSIVE"}}' <<< "$object"
