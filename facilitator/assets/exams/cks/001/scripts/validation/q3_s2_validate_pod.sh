#!/bin/bash
# Validate that the secure pod exists and complies with Pod Security Standards

POD_NAME="secure-pod"
NAMESPACE="api-security"

# Check if pod exists
kubectl get pod $POD_NAME -n $NAMESPACE &> /dev/null
if [ $? -ne 0 ]; then
  echo "❌ Pod '$POD_NAME' not found in namespace '$NAMESPACE'"
  exit 1
fi

# Check if pod is running
POD_STATUS=$(kubectl get pod $POD_NAME -n $NAMESPACE -o jsonpath='{.status.phase}')
if [ "$POD_STATUS" != "Running" ]; then
  echo "❌ Pod '$POD_NAME' is not in Running state (current state: $POD_STATUS)"
  exit 1
fi

# baseline allows a pod to run as root, but none of the following
if ! kubectl get pod $POD_NAME -n $NAMESPACE -o json | jq -e '.spec
    | [.containers[], (.initContainers // [])[]] as $containers
    | ["AUDIT_WRITE", "CHOWN", "DAC_OVERRIDE", "FOWNER", "FSETID", "KILL", "MKNOD", "NET_BIND_SERVICE",
       "SETFCAP", "SETGID", "SETPCAP", "SETUID", "SYS_CHROOT"] as $allowed
    | (.hostNetwork or .hostPID or .hostIPC
       or any(.volumes[]?; has("hostPath"))
       or any($containers[]; .securityContext.privileged == true
           or any(.ports[]?; (.hostPort // 0) != 0)
           or ((.securityContext.capabilities.add // []) - $allowed | length > 0))) | not' > /dev/null; then
  echo "❌ Pod does not comply with the baseline Pod Security Standard"
  exit 1
fi

echo "✅ Pod exists and complies with Pod Security Standards"
exit 0 