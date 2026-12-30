#!/bin/bash
# Validate that 'log-volume' is mounted at /var/my-log in both containers of 'sidecar-pod'.
# The sidecar can be a normal container or an init container that keeps running.

POD=$(kubectl get pod sidecar-pod -n troubleshooting -o json 2>/dev/null)
if [ -z "$POD" ]; then
    echo "Error: Pod 'sidecar-pod' does not exist in namespace 'troubleshooting'"
    exit 1
fi

for CONTAINER in nginx sidecar; do
    if ! jq -e --arg name "$CONTAINER" '
        [.spec.containers[], (.spec.initContainers // [])[]]
        | any(.[]; .name == $name and any(.volumeMounts[]?;
            .name == "log-volume" and (.mountPath | rtrimstr("/")) == "/var/my-log"))' <<< "$POD" > /dev/null; then
        echo "Error: Container '$CONTAINER' does not mount the volume 'log-volume' at /var/my-log"
        exit 1
    fi
done

echo "Success: Volume 'log-volume' is mounted in both containers"
exit 0
