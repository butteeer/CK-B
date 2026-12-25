#!/bin/bash
# All requests reach the new version

kubectl exec client -n forum -- sh -c 'for i in 1 2 3 4 5 6; do wget -T 2 -qO- http://forum | grep -q "green forum" || exit 1; done' 2> /dev/null
