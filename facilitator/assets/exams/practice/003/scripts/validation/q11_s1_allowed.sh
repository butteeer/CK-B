#!/bin/bash
# web can read the Secret web-tls

[ "$(kubectl get rolebinding web-tls-reader -n apps -o jsonpath='{.roleRef.name}')" = "web-tls-reader" ] || exit 1
kubectl auth can-i get secret/web-tls -n apps --as=system:serviceaccount:apps:web > /dev/null
