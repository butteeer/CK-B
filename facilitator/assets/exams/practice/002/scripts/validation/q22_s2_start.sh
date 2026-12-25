#!/bin/bash
# The start page is delivered

kubectl exec client -n blog -- wget -T 3 -qO- --header 'Host: blog.example' http://traefik.kube-system/ 2> /dev/null | grep -q 'Welcome to nginx'
