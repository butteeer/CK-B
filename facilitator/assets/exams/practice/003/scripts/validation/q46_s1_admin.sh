#!/bin/bash
# The certificate with administrator rights is found

name=$(basename "$(xargs < /tmp/exam/answers/admin.txt)") || exit 1
[ -n "$name" ] || exit 1
openssl x509 -in "/tmp/exam/found/$name" -noout -subject | grep -q 'system:masters'
