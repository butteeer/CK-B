#!/bin/bash
# root in the container is a user without rights on the node

. "$(dirname "$0")/../vm.sh"
timeout 60 kubectl rollout status deployment builder -n workshop --timeout=50s > /dev/null || exit 1
pods=$(pods_of workshop builder) || exit 1
for pod in $pods; do
  # The first line says which user of the node is root in the container
  [ "$(k exec "$pod" -n workshop -- id -u)" = 0 ] || exit 1
  k exec "$pod" -n workshop -- cat /proc/1/uid_map | awk 'NR == 1 {exit !($1 == 0 && $2 > 0)}' || exit 1
done
