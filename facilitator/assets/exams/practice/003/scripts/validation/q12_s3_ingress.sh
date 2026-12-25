#!/bin/bash
# The Ingress still uses the Secret

[ "$(kubectl get ingress checkout -n checkout-tls -o jsonpath='{.spec.tls[0].secretName}')" = "checkout-tls" ] || exit 1
kubectl get secret checkout-tls -n checkout-tls -o jsonpath='{.data.tls\.crt}' | base64 -d | openssl x509 -noout -checkend $((2 * 86400)) > /dev/null
