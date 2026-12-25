#!/bin/bash
# The run started by hand is complete

job=$(kubectl get job send-invoices-now -n invoices -o json) || exit 1
jq -e '.status.succeeded == 1 and any(.metadata.ownerReferences[]?; .kind == "CronJob" and .name == "send-invoices")' <<< "$job" || exit 1
kubectl logs job/send-invoices-now -n invoices | grep -qx 'invoices sent'
