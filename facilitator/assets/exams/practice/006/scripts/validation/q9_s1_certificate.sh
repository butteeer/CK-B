#!/bin/bash
# anna has a certificate of the authority, only for clients

cd /tmp/exam/pki || exit 1
openssl verify -CAfile ca.crt -purpose sslclient anna.crt > /dev/null 2>&1 || { echo "anna.crt is not a valid client certificate of the authority"; exit 1; }
openssl x509 -in anna.crt -noout -subject -nameopt multiline | grep -qE 'commonName += anna$' || { echo "The name is not anna"; exit 1; }
openssl verify -CAfile ca.crt -purpose sslserver anna.crt > /dev/null 2>&1 && { echo "The certificate could also be used for a server"; exit 1; }
[ "$(openssl x509 -in anna.crt -noout -pubkey | sha256sum)" = "$(openssl pkey -in anna.key -pubout 2> /dev/null | sha256sum)" ] || { echo "anna.key does not belong to anna.crt"; exit 1; }
