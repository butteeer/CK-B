#!/bin/bash
# The request is approved

[ "$(kubectl get csr mira -o json | jq -r '.spec.signerName + " " + (.status.conditions[]? | select(.type == "Approved") | .status)')" = "kubernetes.io/kube-apiserver-client True" ]
