#!/bin/bash
# The Ingress leads to the Service, with all pages

ingress=$(kubectl get ingress intranet -n intranet -o json) || exit 1
jq -e '.spec.ingressClassName == "traefik" and (.spec.rules | length) == 1 and .spec.rules[0].host == "intranet.example" and (.spec.rules[0].http.paths[0] | .path == "/" and .pathType == "Prefix" and .backend.service.name == "intranet" and .backend.service.port.number == 80)' <<< "$ingress"
