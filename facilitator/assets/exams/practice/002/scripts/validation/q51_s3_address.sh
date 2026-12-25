#!/bin/bash
# The application answers on the external address

address=$(kubectl get service kiosk -n kiosk -o jsonpath='{.status.loadBalancer.ingress[0].ip}'); [ -n "$address" ] || exit 1
kubectl exec client -n kiosk -- wget -T 3 -qO- "http://$address:8090" 2> /dev/null | grep -q 'Welcome to nginx'
