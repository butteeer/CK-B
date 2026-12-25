#!/bin/bash
# StorageClass node-disk binds late

[ "$(kubectl get storageclass node-disk -o jsonpath='{.provisioner} {.volumeBindingMode}')" = "kubernetes.io/no-provisioner WaitForFirstConsumer" ]
