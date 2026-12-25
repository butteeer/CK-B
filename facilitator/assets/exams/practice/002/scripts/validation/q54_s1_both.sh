#!/bin/bash
# Both pages are delivered

kubectl exec client -n landing -- wget -T 2 -qO- http://landing/50x.html 2> /dev/null | grep -qi 'error' || exit 1
kubectl exec client -n landing -- wget -T 2 -qO- http://landing/ 2> /dev/null | grep -qx 'Welcome to our new site'
