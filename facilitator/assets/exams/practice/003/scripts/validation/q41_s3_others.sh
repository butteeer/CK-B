#!/bin/bash
# Everything else still works

kubectl get validatingadmissionpolicy no-shells > /dev/null && kubectl get validatingadmissionpolicybinding no-shells > /dev/null || exit 1
kubectl exec oven -n bakery-prod -- true > /dev/null 2>&1 && exit 1
kubectl exec oven -n bakery-test -- true || exit 1
kubectl logs oven -n bakery-prod | grep -q 'oven is hot' && kubectl run check -n bakery-prod --image=busybox:1.36 --dry-run=server > /dev/null
