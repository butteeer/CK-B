#!/bin/bash
# The constraint has the right settings

object=$(kubectl get deployment web -n spread -o json) || exit 1
jq -e '.spec.template.spec.topologySpreadConstraints // [] | any(
  .maxSkew == 1 and .topologyKey == "kubernetes.io/hostname" and .whenUnsatisfiable == "DoNotSchedule"
  and .labelSelector.matchLabels == {"app": "web"})' <<< "$object"
