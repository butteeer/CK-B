#!/bin/bash
# The scheduler finds its kubeconfig

pod=$(kubectl annotate --local -f /tmp/exam/scheduler/kube-scheduler.yaml -o json checked=yes) || exit 1
jq -e '.spec as $s | $s.containers[0] | (.volumeMounts[] | select(.mountPath == "/etc/kubernetes/scheduler.conf")) as $m
  | (.command + (.args // []) | index("--kubeconfig=/etc/kubernetes/scheduler.conf"))
  and any($s.volumes[]; .name == $m.name and .hostPath.path == "/etc/kubernetes/scheduler.conf")' <<< "$pod"
