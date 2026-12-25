#!/bin/bash
# etcd asks clients for a certificate

pod=$(kubectl annotate --local -f /tmp/exam/cis/node/etc/kubernetes/manifests/etcd.yaml -o json checked=yes) || exit 1
jq -e '.spec.containers[0].command as $command | [$command[] | select(test("^--client-cert-auth"))] == ["--client-cert-auth=true"] and ([$command[] | select(test("^--auto-tls"))] | . == [] or . == ["--auto-tls=false"]) and any($command[]; . == "--trusted-ca-file=/etc/kubernetes/pki/etcd/ca.crt")' <<< "$pod"
