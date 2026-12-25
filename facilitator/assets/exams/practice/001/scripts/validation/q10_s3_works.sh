#!/bin/bash
# The client can look up names but not connect to the API server

kubectl exec client -n locked-down -- nslookup kubernetes.default.svc.cluster.local > /dev/null 2>&1 || exit 1
kubectl exec client -n locked-down -- sh -c 'nc -w 3 "$KUBERNETES_SERVICE_HOST" 443 < /dev/null' > /dev/null 2>&1 && exit 1
exit 0
