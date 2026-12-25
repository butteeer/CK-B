#!/bin/bash
# The certificate of mia is saved

openssl x509 -in /tmp/exam/requests/mia.crt -noout -subject 2> /dev/null | grep -qE 'CN ?= ?mia($|,| )' || exit 1
[ "$(openssl x509 -in /tmp/exam/requests/mia.crt -noout -pubkey)" = "$(kubectl get csr "$(cat /tmp/exam/.request-mia)" -o jsonpath='{.spec.request}' | base64 -d | openssl req -noout -pubkey)" ]
