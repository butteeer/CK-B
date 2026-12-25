#!/bin/bash
# The object weekly and its type are unchanged

[ -z "$(kubectl get namespace old-project --ignore-not-found -o name)" ] || exit 1
[ "$(kubectl get backupplans.vault.example weekly -n vault -o jsonpath='{.spec.every} {.metadata.finalizers[0]} {.metadata.deletionTimestamp}')" = "7d vault.example/remove-copies " ]
