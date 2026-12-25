#!/bin/bash
# Pods can look up intranet.corp.example

kubectl exec probe -n corp -- nslookup intranet.corp.example 2> /dev/null | grep -q '10\.20\.30\.40'
