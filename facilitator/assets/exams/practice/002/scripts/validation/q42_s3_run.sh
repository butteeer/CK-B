#!/bin/bash
# A run is repeated once and stopped after 15 minutes

cron=$(kubectl get cronjob send-invoices -n invoices -o json) || exit 1
jq -e '.spec.jobTemplate.spec | .backoffLimit == 1 and .activeDeadlineSeconds == 900' <<< "$cron"
