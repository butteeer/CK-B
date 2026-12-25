#!/bin/bash
# Its key is found

name=$(basename "$(xargs < /tmp/exam/answers/key.txt)") || exit 1
[ -n "$name" ] || exit 1
public=$(openssl pkey -in "/tmp/exam/found/$name" -pubout 2> /dev/null) || exit 1
for certificate in /tmp/exam/found/cert-*.crt; do
  openssl x509 -in "$certificate" -noout -subject | grep -q 'system:masters' && [ "$(openssl x509 -in "$certificate" -noout -pubkey)" = "$public" ] && exit 0
done
exit 1
