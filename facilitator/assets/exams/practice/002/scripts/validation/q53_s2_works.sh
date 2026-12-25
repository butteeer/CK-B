#!/bin/bash
# The Pod finds the Service hammer

address=$(kubectl get service hammer -n tools -o jsonpath='{.spec.clusterIP}'); [ -n "$address" ] || exit 1
kubectl exec resolver -n tools -- nslookup hammer 2> /dev/null | grep -qF "$address"
