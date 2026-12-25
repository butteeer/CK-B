#!/bin/bash
# Only known users get in, and their rights are checked

pod=$(kubectl annotate --local -f /tmp/exam/apiserver/kube-apiserver.yaml -o json checked=yes) || exit 1
jq -e 'def flag(name): [.spec.containers[0].command[] | select(startswith("--" + name + "=")) | split("=")[1:] | join("=")];
  flag("anonymous-auth") == ["false"] and flag("authorization-mode") == ["Node,RBAC"]' <<< "$pod"
