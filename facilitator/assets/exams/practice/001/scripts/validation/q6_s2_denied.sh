#!/bin/bash
# ci-bot can no longer use Secrets and ConfigMaps

can() { kubectl auth can-i "$1" "$2" -n ci --as=system:serviceaccount:ci:ci-bot > /dev/null; }
can get pods || exit 1
for resource in secrets configmaps; do
  for verb in get list create delete; do can $verb $resource && exit 1; done
done
exit 0
