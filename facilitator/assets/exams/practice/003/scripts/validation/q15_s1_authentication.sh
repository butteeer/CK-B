#!/bin/bash
# Only known users are accepted

config=$(kubectl annotate --local -f /tmp/exam/kubelet/config.yaml -o json checked=yes) || exit 1
jq -e '.authentication | .anonymous.enabled == false and .webhook.enabled == true and .x509.clientCAFile == "/etc/kubernetes/pki/ca.crt"' <<< "$config"
