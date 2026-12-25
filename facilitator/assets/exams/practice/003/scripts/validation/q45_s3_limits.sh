#!/bin/bash
# It is valid for 90 days and only for a server

cd /tmp/exam/ca || exit 1
start=$(date -d "$(openssl x509 -in registry.crt -noout -startdate | cut -d= -f2)" +%s) || exit 1
end=$(date -d "$(openssl x509 -in registry.crt -noout -enddate | cut -d= -f2)" +%s) || exit 1
[ $(( (end - start) / 86400 )) = 90 ] || exit 1
[ "$(openssl x509 -in registry.crt -noout -ext extendedKeyUsage | tail -n +2 | xargs)" = "TLS Web Server Authentication" ] || exit 1
! openssl x509 -in registry.crt -noout -ext basicConstraints 2> /dev/null | grep -q 'CA:TRUE'
