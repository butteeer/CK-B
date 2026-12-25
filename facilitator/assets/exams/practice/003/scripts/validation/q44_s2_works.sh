#!/bin/bash
# They still work inside the cluster, and website is unchanged

[ "$(kubectl get services website dashboard queue-admin -n office-tools -o jsonpath='{.items[*].spec.type}')" = "LoadBalancer ClusterIP ClusterIP" ] || exit 1
for address in website:8088 dashboard:3000 queue-admin:15672; do kubectl exec client -n office-tools -- wget -T 2 -qO- "http://$address" 2> /dev/null | grep -q 'Welcome to nginx' || exit 1; done
