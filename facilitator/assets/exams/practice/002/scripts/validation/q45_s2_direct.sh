#!/bin/bash
# The Pod direct was placed on the node by hand

pod=$(kubectl get pod direct -n night -o json --show-managed-fields) || exit 1
jq -e '.status.phase == "Running" and .spec.nodeName == "k3d-cluster-agent-1" and .spec.containers[0].image == "registry.k8s.io/pause:3.9" and any(.metadata.managedFields[]; .fieldsV1["f:spec"]["f:nodeName"] != null)' <<< "$pod"
