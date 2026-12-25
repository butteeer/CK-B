#!/bin/bash
# The Ingress is gone

kubectl get httproutes.gateway.networking.k8s.io booking -n booking > /dev/null || exit 1
[ -z "$(kubectl get ingress booking -n booking --ignore-not-found -o name)" ]
