#!/bin/bash
# It is valid for both names and the address

cd /tmp/exam/ca || exit 1
openssl verify -CAfile ca.crt -verify_hostname registry.internal registry.crt > /dev/null 2>&1 || exit 1
openssl verify -CAfile ca.crt -verify_hostname registry.office.svc registry.crt > /dev/null 2>&1 || exit 1
openssl verify -CAfile ca.crt -verify_ip 10.20.30.40 registry.crt > /dev/null 2>&1 || exit 1
# Clients ignore the common name, so all names have to be alternative names
[ "$(openssl x509 -in registry.crt -noout -ext subjectAltName | grep -oE '(DNS|IP Address):[^, ]+' | sort | tr '\n' ' ')" = "DNS:registry.internal DNS:registry.office.svc IP Address:10.20.30.40 " ]
