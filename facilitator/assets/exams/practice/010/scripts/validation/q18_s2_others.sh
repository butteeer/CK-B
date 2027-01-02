#!/bin/bash
# The other certificates are still the same

. "$(dirname "$0")/../vm.sh"
# The end of the certificate that the API server shows to its clients, checked against the CA of the cluster
served_for() {
  on cp1 <<EOF
echo | timeout 10 openssl s_client -connect cluster-endpoint:6443 -servername cluster-endpoint -verify_hostname cluster-endpoint \
  -verify_return_error -CAfile /etc/kubernetes/pki/ca.crt 2> /dev/null | openssl x509 -noout -checkend $(($1 * 86400)) > /dev/null 2>&1
EOF
}
served_for 300 && [ -s /tmp/exam/.certificates ] && { echo 'cd /etc/kubernetes && sha256sum --quiet -c <<LIST'; cat /tmp/exam/.certificates; echo LIST; } | on cp1 > /dev/null 2>&1
