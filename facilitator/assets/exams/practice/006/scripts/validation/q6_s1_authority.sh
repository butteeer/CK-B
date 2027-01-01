#!/bin/bash
# The authority can sign certificates, and its key is protected

cd /tmp/exam/ca || exit 1
openssl x509 -in ca.crt -noout -ext basicConstraints 2> /dev/null | grep -q 'CA:TRUE' || { echo "ca.crt is not a certificate authority"; exit 1; }
openssl verify -CAfile ca.crt ca.crt > /dev/null 2>&1 || { echo "ca.crt is not valid"; exit 1; }
[ "$(openssl x509 -in ca.crt -noout -pubkey | sha256sum)" = "$(openssl pkey -in ca.key -passin pass: -pubout 2> /dev/null | sha256sum)" ] || { echo "ca.key does not belong to ca.crt"; exit 1; }
[ $((0$(stat -c %a ca.key) & 077)) = 0 ] || { echo "Others can read ca.key"; exit 1; }
