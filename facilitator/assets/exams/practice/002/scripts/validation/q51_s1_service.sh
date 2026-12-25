#!/bin/bash
# The Service has the right type and ports

service=$(kubectl get service kiosk -n kiosk -o json) || exit 1
jq -e '.spec.type == "LoadBalancer" and (.spec.ports | length) == 1 and .spec.ports[0].port == 8090 and .spec.ports[0].targetPort == 80' <<< "$service"
