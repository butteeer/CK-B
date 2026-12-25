#!/bin/bash
# Validate script for Question 8, Step 2: Check if Redis chart is installed with correct values

# Check if helm command is available
if ! command -v helm &> /dev/null; then
  echo "❌ Helm command not found in PATH"
  exit 1
fi

# Check if the release exists
release_info=$(helm list -n default -f "cache-db" 2>&1)

if [ $? -ne 0 ] || ! echo "$release_info" | grep -q "cache-db"; then
  echo "❌ Release 'cache-db' not found in namespace 'default'"
  echo "Current releases:"
  helm list -n default
  exit 1
fi

# Check if it's using the Redis chart
chart=$(helm list -n default -f "cache-db" -o json | jq -r '.[0].chart')
if [[ "$chart" != *"redis"* ]]; then
  echo "❌ Release 'cache-db' is not using a Redis chart (chart: $chart)"
  exit 1
fi

# Check what the chart created. It ignores values that it does not know
# 1. Check password
password_set=$(kubectl get secret -n default -l app.kubernetes.io/instance=cache-db -o json | jq -r '.items[].data["redis-password"] // empty' | base64 -d)
if [ "$password_set" != "password123" ]; then
  echo "❌ Redis password is not set to 'password123'"
  exit 1
fi

# 2. Check persistence
statefulsets=$(kubectl get statefulset -n default -l app.kubernetes.io/instance=cache-db -o json)
if ! echo "$statefulsets" | jq -e 'any(.items[]; (.spec.volumeClaimTemplates // []) | length > 0)' > /dev/null; then
  echo "❌ Redis persistence is not enabled"
  exit 1
fi

# 3. Check resources
if ! echo "$statefulsets" | jq -e 'any(.items[].spec.template.spec.containers[].resources.limits; .memory == "256Mi" and .cpu == "100m")' > /dev/null; then
  echo "❌ Redis resource limits are not set correctly"
  echo "Expected memory: 256Mi and cpu: 100m, found:"
  echo "$statefulsets" | jq -c '.items[].spec.template.spec.containers[].resources.limits'
  exit 1
fi

echo "✅ Redis chart is installed with correct values"
echo "Release information:"
echo "$release_info"
exit 0 