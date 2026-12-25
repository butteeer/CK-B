#!/bin/bash
# The kubelet finds the certificate of the cluster

config=$(kubectl annotate --local -f /tmp/exam/depot-3/config.yaml -o json checked=yes) || exit 1
jq -e '.authentication.x509.clientCAFile == "/etc/kubernetes/pki/ca.crt"' <<< "$config"
