#!/bin/bash
# Members can still do everything they need

can() { kubectl auth can-i "$@" --as=dora --as-group=helpdesk > /dev/null 2>&1; }
can impersonate users && exit 1
for right in 'list pods' 'delete pods' 'get pods --subresource=log' 'list events' 'list roles' 'get rolebindings' 'list serviceaccounts'; do can $right || exit 1; done
