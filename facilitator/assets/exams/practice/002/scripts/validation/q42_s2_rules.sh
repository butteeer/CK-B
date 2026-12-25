#!/bin/bash
# Overlaps, late starts and the history follow the rules

cron=$(kubectl get cronjob send-invoices -n invoices -o json) || exit 1
jq -e '.spec | .concurrencyPolicy == "Forbid" and .startingDeadlineSeconds == 600 and .successfulJobsHistoryLimit == 2 and .failedJobsHistoryLimit == 5' <<< "$cron"
