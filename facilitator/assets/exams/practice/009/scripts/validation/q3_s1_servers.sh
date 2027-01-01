#!/bin/bash
# The servers were created by OpenTofu, and have their pages

. "$(dirname "$0")/cloud.sh"
pages 2
state=$(tofu show -json 2> /dev/null)
for server in shop-1 shop-2; do
  grep -q "$(docker inspect -f '{{.Id}}' $server)" <<< "$state" || fail "$server is not managed by OpenTofu"
done
