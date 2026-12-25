#!/bin/bash
# The operator has created the ConfigMap

kubectl get configmap note-welcome -n office > /dev/null || exit 1
kubectl logs deployment/notes-operator -n notes-system | grep -q 'created ConfigMap note-welcome'
