#!/bin/bash
# Only port 53 is allowed, over UDP and TCP

object=$(kubectl get networkpolicy dns-only -n locked-down -o json) || exit 1
jq -e '
  [.spec.egress[]? | (.ports // [{}])[] | "\(.protocol // "TCP") \(.port)"] | unique == ["TCP 53", "UDP 53"]' <<< "$object"
