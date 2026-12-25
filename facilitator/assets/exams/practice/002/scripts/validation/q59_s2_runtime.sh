#!/bin/bash
# The kubelet finds the container runtime

config=$(kubectl annotate --local -f /tmp/exam/depot-3/config.yaml -o json checked=yes) || exit 1
jq -e '.containerRuntimeEndpoint | sub("^unix://"; "") == "/run/containerd/containerd.sock"' <<< "$config"
