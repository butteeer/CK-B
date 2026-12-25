#!/bin/bash
# It starts at the right time

cron=$(kubectl get cronjob send-invoices -n invoices -o json) || exit 1
jq -e '(.spec.schedule | ascii_downcase | test("^30 0?2 \\* \\* (1-5|mon-fri)$")) and .spec.timeZone == "Europe/Berlin"' <<< "$cron"
