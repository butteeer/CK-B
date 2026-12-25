#!/bin/bash
# api and worker reach the ledger

kubectl get networkpolicy ledger-access -n billing > /dev/null 2>&1 || exit 1
for pod in api worker; do
  [ "$(kubectl exec $pod -n billing -- wget -qO- -T 3 http://ledger:8080 2> /dev/null)" = invoices ] || exit 1
done
