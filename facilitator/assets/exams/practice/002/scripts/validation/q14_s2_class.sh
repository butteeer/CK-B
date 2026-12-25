#!/bin/bash
# The StorageClass keep has the right settings

class=$(kubectl get storageclass keep -o json) || exit 1
jq -e '.provisioner == "rancher.io/local-path" and .reclaimPolicy == "Retain" and .volumeBindingMode == "WaitForFirstConsumer"' <<< "$class"
