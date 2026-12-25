#!/bin/bash
# Everything else is blocked

kubectl get networkpolicy ledger-access -n billing > /dev/null 2>&1 || exit 1
reach() { kubectl exec "$1" -n billing -- wget -qO- -T 2 "http://ledger:$2" > /dev/null 2>&1; }
# Without this, a ledger that is down would count as protected
reach api 8080 || exit 1
! reach website 8080 && ! reach old-worker 8080 && ! reach api 9090
