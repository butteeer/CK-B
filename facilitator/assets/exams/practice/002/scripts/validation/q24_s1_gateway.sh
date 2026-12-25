#!/bin/bash
# The Gateway ends TLS for the host

gateway=$(kubectl get gateways.gateway.networking.k8s.io booking -n booking -o json) || exit 1
jq -e '.spec.gatewayClassName == "edge" and (.spec.listeners | length) == 1 and (.spec.listeners[0] | .protocol == "HTTPS" and .port == 443 and .hostname == "booking.example" and (.tls.mode // "Terminate") == "Terminate" and [.tls.certificateRefs[].name] == ["booking-tls"])' <<< "$gateway"
