#!/bin/bash
# It is made for checkout.example and matches its key

secret=$(kubectl get secret checkout-tls -n checkout-tls -o json) || exit 1
cert=$(jq -r '.data["tls.crt"]' <<< "$secret" | base64 -d); key=$(jq -r '.data["tls.key"]' <<< "$secret" | base64 -d)
openssl x509 -noout -checkend $((2 * 86400)) <<< "$cert" > /dev/null || exit 1
openssl x509 -noout -ext subjectAltName <<< "$cert" | grep -q 'DNS:checkout.example' || exit 1
[ "$(openssl x509 -noout -pubkey <<< "$cert")" = "$(openssl pkey -pubout <<< "$key")" ]
