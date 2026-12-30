#!/bin/bash
# Validate logging functionality

NAMESPACE="monitoring"
POD_NAME="logger"

# Print the name of the first container with this image, whatever its registry or tag
container_with_image() {
    kubectl get pod $POD_NAME -n $NAMESPACE -o json 2>/dev/null | jq -r --arg image "$1" \
        '[.spec.containers[] | select((.image | split("@")[0] | split("/")[-1] | split(":")[0]) == $image)][0].name // empty'
}
BUSYBOX_CONTAINER=$(container_with_image busybox)
FLUENTD_CONTAINER=$(container_with_image fluentd)
if [ -z "$BUSYBOX_CONTAINER" ] || [ -z "$FLUENTD_CONTAINER" ]; then
    echo "❌ Pod '$POD_NAME' does not have a busybox and a fluentd container"
    exit 1
fi

# Check if log file exists and is being written to
kubectl exec -n $NAMESPACE $POD_NAME -c "$BUSYBOX_CONTAINER" -- ls -l /var/log/app.log &> /dev/null
if [ $? -ne 0 ]; then
    echo "❌ Log file /var/log/app.log does not exist"
    exit 1
fi

# Check if log file has recent entries
LOG_ENTRIES=$(kubectl exec -n $NAMESPACE $POD_NAME -c "$BUSYBOX_CONTAINER" -- wc -l /var/log/app.log | awk '{print $1}')
if [ "$LOG_ENTRIES" -lt 1 ]; then
    echo "❌ Log file has no entries"
    exit 1
fi

# Check if fluentd container is running
FLUENTD_STATUS=$(kubectl get pod $POD_NAME -n $NAMESPACE -o jsonpath="{.status.containerStatuses[?(@.name==\"$FLUENTD_CONTAINER\")].state.running}")
if [ -z "$FLUENTD_STATUS" ]; then
    echo "❌ Fluentd container is not running"
    exit 1
fi

# Check if fluentd has correct configuration
FLUENTD_CONFIG=$(kubectl exec -n $NAMESPACE $POD_NAME -c "$FLUENTD_CONTAINER" -- cat /fluentd/etc/fluent.conf)
if [[ ! "$FLUENTD_CONFIG" =~ "source" ]] || [[ ! "$FLUENTD_CONFIG" =~ "match" ]]; then
    echo "❌ Fluentd configuration is incomplete"
    exit 1
fi

# Check if log volume is properly mounted
VOLUME_MOUNT=$(kubectl get pod $POD_NAME -n $NAMESPACE -o jsonpath='{.spec.volumes[?(@.name=="log-volume")].emptyDir}')
if [ -z "$VOLUME_MOUNT" ]; then
    echo "❌ Log volume is not properly configured"
    exit 1
fi

echo "✅ Logging configuration is correct and functional"
exit 0 