#!/bin/bash
# Pods only accept connections from their own namespace

get() { kubectl exec client -n "$1" -- wget -T 2 -qO- "http://web.$2" 2> /dev/null | grep -q 'Welcome to nginx'; }
kubectl get networkpolicy same-namespace -n team-red > /dev/null && kubectl get networkpolicy same-namespace -n team-blue > /dev/null || exit 1
get team-red team-red && get team-blue team-blue || exit 1
get team-red team-blue && exit 1
get team-blue team-red && exit 1
exit 0
