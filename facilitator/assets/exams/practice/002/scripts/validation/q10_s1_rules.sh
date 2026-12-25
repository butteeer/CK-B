#!/bin/bash
# The Ingress has both paths for store.example

ingress=$(kubectl get ingress store -n store -o json) || exit 1
jq -e '.spec.ingressClassName == "traefik" and ([.spec.rules[] | select(.host == "store.example") | .http.paths[]] | any(.path == "/api" and .pathType == "Prefix" and .backend.service.name == "api") and any(.path == "/" and .backend.service.name == "front"))' <<< "$ingress"
