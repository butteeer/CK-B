#!/bin/bash
# CronJob and PodDisruptionBudget are in the cluster

job=$(kubectl get cronjob clean-up -n intranet -o json) || exit 1
budget=$(kubectl get poddisruptionbudget intranet -n intranet -o json) || exit 1
jq -e '.spec.schedule == "15 3 * * *" and .spec.concurrencyPolicy == "Forbid"' <<< "$job" && jq -e '.spec.minAvailable == 1 and .spec.selector.matchLabels.app == "intranet"' <<< "$budget"
