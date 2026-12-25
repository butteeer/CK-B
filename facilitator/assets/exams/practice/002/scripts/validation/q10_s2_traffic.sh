#!/bin/bash
# Requests reach the right application

ask() { kubectl exec client -n store -- wget -q -T 4 -O - --header 'Host: store.example' "http://traefik.kube-system$1"; }
[ "$(ask /)" = "front" ] && [ "$(ask /cart)" = "front" ] && [ "$(ask /api/items)" = "api" ]
