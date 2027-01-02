#!/bin/bash
# The API server uses a certificate that is valid for most of a year

. "$(dirname "$0")/../vm.sh"
# The end of the certificate that the API server shows to its clients, checked against the CA of the cluster
served_for() {
  on cp1 <<EOF
echo | timeout 10 openssl s_client -connect cluster-endpoint:6443 -servername cluster-endpoint -verify_hostname cluster-endpoint \
  -verify_return_error -CAfile /etc/kubernetes/pki/ca.crt 2> /dev/null | openssl x509 -noout -checkend $(($1 * 86400)) > /dev/null 2>&1
EOF
}
# Still the old certificate in the file: waiting would not help
on cp1 <<< 'openssl x509 -in /etc/kubernetes/pki/apiserver.crt -noout -checkend $((300 * 86400)) > /dev/null' || exit 1
within 70 served_for 300 && k get --raw /readyz > /dev/null
