#!/bin/bash
# All Pods of the namespace need mutual TLS

object=$(kubectl get peerauthentications.security.istio.io default -n mesh-shop -o json) || exit 1
jq -e '.spec.mtls.mode == "STRICT" and (.spec.selector.matchLabels // {}) == {} and (.spec.portLevelMtls // {}) == {}' <<< "$object"
