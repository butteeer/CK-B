#!/bin/bash
# Each Pod can be found under its own name

[ "$(kubectl get statefulset members -n raft -o jsonpath='{.metadata.generation} {.spec.serviceName}')" = "1 peers" ] || exit 1
for i in 0 1 2; do
  address=$(kubectl get pod members-$i -n raft -o jsonpath='{.status.podIP}'); [ -n "$address" ] || exit 1
  kubectl exec probe -n raft -- nslookup members-$i.peers.raft.svc.cluster.local 2> /dev/null | grep -qF "$address" || exit 1
done
