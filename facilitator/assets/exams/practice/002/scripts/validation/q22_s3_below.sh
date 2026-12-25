#!/bin/bash
# Pages below it are delivered

kubectl exec client -n blog -- wget -T 3 -qO- --header 'Host: blog.example' http://traefik.kube-system/50x.html 2> /dev/null | grep -qi 'error'
