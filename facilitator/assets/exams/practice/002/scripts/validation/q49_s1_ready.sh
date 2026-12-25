#!/bin/bash
# The application has read its settings

[ "$(kubectl get deployment flags -n flags -o jsonpath='{.status.readyReplicas}')" = 1 ] && kubectl auth can-i get configmap/flags-settings -n flags --as=system:serviceaccount:flags:flags > /dev/null
