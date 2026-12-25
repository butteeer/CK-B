#!/bin/bash
# The database answers under the new name

kubectl exec client -n orders -- wget -T 3 -qO- http://legacy-db:5432 2> /dev/null | grep -q 'legacy database ok'
