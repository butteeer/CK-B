#!/bin/bash
# The Pod probe can look up a Service

kubectl exec probe -n lookup -- nslookup kubernetes.default.svc.cluster.local > /dev/null 2>&1
