#!/bin/bash
# Members can no longer become administrators

can() { kubectl auth can-i "$@" --as=dora --as-group=helpdesk > /dev/null 2>&1; }
can list pods || exit 1
for right in 'impersonate users' 'impersonate groups' 'impersonate serviceaccounts' 'create serviceaccounts --subresource=token' \
  'bind clusterroles' 'bind roles' 'escalate roles' 'create roles' 'create rolebindings' 'update rolebindings' 'get secrets' 'create pods'; do can $right && exit 1; done
exit 0
