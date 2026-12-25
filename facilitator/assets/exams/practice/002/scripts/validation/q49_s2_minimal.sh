#!/bin/bash
# It may read this ConfigMap and nothing else

can() { kubectl auth can-i "$@" -n flags --as=system:serviceaccount:flags:flags > /dev/null 2>&1; }
can get configmap/flags-settings || exit 1
can get configmap/other-settings && exit 1
can list configmaps && exit 1
can update configmap/flags-settings && exit 1
can get secrets && exit 1
kubectl auth can-i get configmap/flags-settings -n flags --as=system:serviceaccount:default:flags > /dev/null 2>&1 && exit 1
exit 0
