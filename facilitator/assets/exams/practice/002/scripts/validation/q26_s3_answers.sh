#!/bin/bash
# Both Services answer

for name in shop-web shop-api; do kubectl exec client -n shop -- wget -T 2 -qO- "http://$name" 2> /dev/null | grep -q 'Welcome to nginx' || exit 1; done
