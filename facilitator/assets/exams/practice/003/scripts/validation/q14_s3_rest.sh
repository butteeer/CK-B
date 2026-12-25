#!/bin/bash
# Profiling is off, TLS is at least 1.2, and the rest is unchanged

pod=$(kubectl annotate --local -f /tmp/exam/apiserver/kube-apiserver.yaml -o json checked=yes) || exit 1
jq -e '.spec.containers[0].command as $command | ($command | index("--profiling=false")) and any($command[]; test("^--tls-min-version=VersionTLS1[23]$")) and ($command | length) == 14
  and all("--advertise-address=10.0.0.10", "--allow-privileged=true", "--client-ca-file=/etc/kubernetes/pki/ca.crt", "--etcd-servers=https://127.0.0.1:2379", "--secure-port=6443"; . as $flag | $command | index($flag))' <<< "$pod"
