#!/bin/bash
# Key, subject and alternative names are the same

cert=/tmp/exam/pki/$(cat /tmp/exam/.expiring).crt
openssl x509 -in "$cert" -noout -checkend $((360 * 86400)) > /dev/null || exit 1
[ "$(openssl x509 -in "$cert" -noout -pubkey)" = "$(cat /tmp/exam/.expiring-key)" ] || exit 1
[ "$(openssl x509 -in "$cert" -noout -subject -ext subjectAltName)" = "$(cat /tmp/exam/.expiring-names)" ]
