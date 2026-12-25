#!/bin/bash
# Ten requests in a row are answered

kubectl exec client -n storefront -- sh -c 'for i in 1 2 3 4 5 6 7 8 9 10; do wget -T 2 -qO /dev/null http://cart || exit 1; done' 2> /dev/null
