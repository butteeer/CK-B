#!/bin/bash
# It is still the original volume, and its data is kept

[ "$(kubectl get pv billing-data -o jsonpath='{.status.phase} {.spec.persistentVolumeReclaimPolicy}')" = "Bound Retain" ] || exit 1
[ "$(kubectl get pv billing-data -o jsonpath='{.metadata.uid}')" = "$(cat /tmp/exam/.billing-volume)" ]
