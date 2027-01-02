#!/bin/bash
# The container uses the profile: it can read files, but not write them

. "$(dirname "$0")/../vm.sh"
timeout 60 kubectl rollout status deployment resizer -n gallery --timeout=50s > /dev/null || exit 1
pods=$(pods_of gallery resizer) || exit 1
for pod in $pods; do
  k exec "$pod" -n gallery -- cat /proc/1/attr/current | grep -q '^gallery-readonly (enforce)' || exit 1
  k exec "$pod" -n gallery -- cat /etc/hostname > /dev/null || exit 1
  k exec "$pod" -n gallery -- touch /tmp/probe 2>&1 | grep -q 'Permission denied' || exit 1
done
