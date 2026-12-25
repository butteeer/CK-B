#!/bin/bash
# The new certificate is valid for about a year

kubectl get secret checkout-tls -n checkout-tls -o jsonpath='{.data.tls\.crt}' | base64 -d > /tmp/exam/.cert.pem || exit 1
openssl x509 -in /tmp/exam/.cert.pem -noout -checkend $((360 * 86400)) > /dev/null || exit 1
openssl x509 -in /tmp/exam/.cert.pem -noout -checkend $((370 * 86400)) > /dev/null && exit 1
exit 0
