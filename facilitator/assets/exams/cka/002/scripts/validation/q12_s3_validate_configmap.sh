#!/bin/bash
# Validate that the deployment mounts the ConfigMap nginx-config as the volume nginx-index
set -e

NAMESPACE="kustomize"

# Kustomize adds a suffix to the name of a generated ConfigMap
CONFIGMAP_NAME=$(kubectl get deployment nginx -n $NAMESPACE -o jsonpath='{.spec.template.spec.volumes[?(@.name=="nginx-index")].configMap.name}')
if [[ ! "$CONFIGMAP_NAME" =~ ^nginx-config(-[a-z0-9]+)?$ ]]; then
    echo "The volume nginx-index of the deployment does not use the ConfigMap nginx-config"
    exit 1
fi

CONFIG_CONTENT=$(kubectl get configmap "$CONFIGMAP_NAME" -n $NAMESPACE -o jsonpath='{.data.index\.html}')
if [[ "$CONFIG_CONTENT" != "Welcome to Production" ]]; then
    echo "Incorrect ConfigMap content. Expected 'Welcome to Production', got '$CONFIG_CONTENT'"
    exit 1
fi

MOUNT_PATH=$(kubectl get deployment nginx -n $NAMESPACE -o jsonpath='{.spec.template.spec.containers[0].volumeMounts[?(@.name=="nginx-index")].mountPath}')
if [[ -z "$MOUNT_PATH" ]]; then
    echo "ConfigMap not mounted in deployment"
    exit 1
fi

echo "ConfigMap validation successful"
exit 0
