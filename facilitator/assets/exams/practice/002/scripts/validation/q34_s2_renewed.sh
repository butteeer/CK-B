#!/bin/bash
# It is valid for a year and signed by the authority

cert=/tmp/exam/pki/$(cat /tmp/exam/.expiring).crt
openssl x509 -in "$cert" -noout -checkend $((360 * 86400)) > /dev/null || exit 1
openssl x509 -in "$cert" -noout -checkend $((370 * 86400)) > /dev/null && exit 1
openssl verify -CAfile /tmp/exam/pki/ca.crt "$cert" > /dev/null 2>&1
