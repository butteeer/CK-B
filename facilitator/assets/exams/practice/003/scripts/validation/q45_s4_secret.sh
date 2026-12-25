#!/bin/bash
# The Secret contains the certificate and the key

secret=$(kubectl get secret registry-tls -n office -o json) || exit 1
[ "$(jq -r .type <<< "$secret")" = kubernetes.io/tls ] || exit 1
jq -r '.data["tls.crt"]' <<< "$secret" | base64 -d | cmp -s - /tmp/exam/ca/registry.crt || exit 1
jq -r '.data["tls.key"]' <<< "$secret" | base64 -d | cmp -s - /tmp/exam/ca/registry.key
