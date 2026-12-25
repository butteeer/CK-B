#!/bin/bash
# The certificate is signed by the CA and belongs to the key

cd /tmp/exam/ca || exit 1
[ -s registry.crt ] && [ -s registry.key ] || exit 1
openssl verify -CAfile ca.crt registry.crt > /dev/null 2>&1 || exit 1
[ "$(openssl x509 -in registry.crt -noout -pubkey)" = "$(openssl pkey -in registry.key -pubout)" ] || exit 1
[ "$(openssl pkey -in registry.key -pubout)" != "$(openssl pkey -in ca.key -pubout)" ]
