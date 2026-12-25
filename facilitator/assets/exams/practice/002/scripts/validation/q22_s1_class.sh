#!/bin/bash
# The Ingress is handled by the controller of this cluster

[ "$(kubectl get ingress blog -n blog -o jsonpath='{.spec.ingressClassName}')" = "traefik" ]
