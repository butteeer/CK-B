#!/bin/bash
# The probe asks the right port

pod=$(kubectl annotate --local -f /tmp/exam/scheduler/kube-scheduler.yaml -o json checked=yes) || exit 1
jq -e '.spec.containers[0] | .image == "registry.k8s.io/kube-scheduler:v1.31.5"
  and (.livenessProbe.httpGet | .port == 10259 and .scheme == "HTTPS" and .host == "127.0.0.1" and .path == "/healthz")' <<< "$pod"
