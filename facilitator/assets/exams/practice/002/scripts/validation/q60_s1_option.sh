#!/bin/bash
# The scheduler accepts its options

pod=$(kubectl annotate --local -f /tmp/exam/scheduler/kube-scheduler.yaml -o json checked=yes) || exit 1
jq -e '.spec.containers[0] | (.command + (.args // [])) as $c
  | ($c | any(. == "--leader-elect=true" or . == "--leader-elect"))
  and ($c | index("--authentication-kubeconfig=/etc/kubernetes/scheduler.conf") and index("--authorization-kubeconfig=/etc/kubernetes/scheduler.conf") and index("--bind-address=127.0.0.1"))' <<< "$pod"
