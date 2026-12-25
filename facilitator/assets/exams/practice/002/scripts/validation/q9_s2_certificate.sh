#!/bin/bash
# The certificate belongs to the key and to mira

cd /tmp/exam/mira || exit 1
[ -s mira.crt ] || exit 1
openssl x509 -in mira.crt -noout -subject | grep -qE 'CN ?= ?mira$' || exit 1
[ "$(openssl x509 -in mira.crt -noout -pubkey)" = "$(openssl pkey -in mira.key -pubout)" ]
