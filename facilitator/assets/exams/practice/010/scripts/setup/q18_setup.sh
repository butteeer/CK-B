#!/bin/bash
# Question 18: Renew a certificate of a running API server

. "$(dirname "$0")/../vm.sh"
on cp1 <<'EOF' || { echo "ERROR: the certificate could not be made"; exit 1; }
cd /etc/kubernetes/pki && work=$(mktemp -d) || exit 1
trap 'rm -rf "$work"' EXIT
kubectl --kubeconfig /etc/kubernetes/admin.conf get configmap kubeadm-config -n kube-system -o jsonpath='{.data.ClusterConfiguration}' \
  | sed '/^certificateValidityPeriod:/d' > "$work/config.yaml"
echo 'certificateValidityPeriod: 72h0m0s' >> "$work/config.yaml"
mv apiserver.crt apiserver.key "$work/"
kubeadm init phase certs apiserver --config "$work/config.yaml" > /dev/null 2>&1 || { mv "$work"/apiserver.* .; exit 1; }
EOF
# The API server has to use it before the question starts
served_for() {
  on cp1 <<EOF
echo | timeout 10 openssl s_client -connect cluster-endpoint:6443 -servername cluster-endpoint -verify_hostname cluster-endpoint \
  -verify_return_error -CAfile /etc/kubernetes/pki/ca.crt 2> /dev/null | openssl x509 -noout -checkend $(($1 * 86400)) > /dev/null 2>&1
EOF
}
short() { ! served_for 5 && k get --raw /readyz; }
within 100 short || { echo "ERROR: the API server does not use the certificate"; exit 1; }
mkdir -p /tmp/exam
on cp1 <<< 'cd /etc/kubernetes && find pki -name "*.crt" ! -name apiserver.crt | sort | xargs sha256sum && sha256sum *.conf' > /tmp/exam/.certificates
[ -s /tmp/exam/.certificates ]
