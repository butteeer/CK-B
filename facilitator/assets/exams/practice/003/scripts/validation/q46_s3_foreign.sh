#!/bin/bash
# The certificate of another CA is found

name=$(basename "$(xargs < /tmp/exam/answers/foreign.txt)") || exit 1
[[ "$name" == cert-* ]] && [ -s "/tmp/exam/found/$name" ] || exit 1
! openssl verify -CAfile /tmp/exam/found/ca.crt "/tmp/exam/found/$name" > /dev/null 2>&1
