#!/bin/bash
# ci-bot can get, list and watch Pods, and nothing else with them

can() { kubectl auth can-i "$1" "$2" -n ci --as=system:serviceaccount:ci:ci-bot > /dev/null; }
for verb in get list watch; do can $verb pods || exit 1; done
for verb in create update patch delete deletecollection; do can $verb pods && exit 1; done
exit 0
