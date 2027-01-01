#!/bin/bash
# The state is in a Secret of the cluster

. "$(dirname "$0")/project.sh"
name=$(cat "$original/shop.txt")
kubectl get secret tfstate-default-shop -n tofu-state -o jsonpath='{.data.tfstate}' 2> /dev/null | base64 -d | gzip -d 2> /dev/null > cluster.json
[ -s cluster.json ] || fail "There is no state in the Secret tfstate-default-shop"
grep -q "\"$name\"" cluster.json || fail "The state in the cluster does not have the resources from before"
