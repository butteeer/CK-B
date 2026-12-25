#!/bin/bash
# PersistentVolume node-disk-1 is tied to the labelled node

volume=$(kubectl get pv node-disk-1 -o json) || exit 1
jq -e '.spec | .local.path == "/tmp" and .storageClassName == "node-disk" and .capacity.storage == "1Gi" and .accessModes == ["ReadWriteOnce"]
  and (.nodeAffinity.required.nodeSelectorTerms | all(any(.matchExpressions[]?; .key == "disk" and .values == ["fast"])))' <<< "$volume"
