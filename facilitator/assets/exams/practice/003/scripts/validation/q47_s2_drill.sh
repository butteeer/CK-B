#!/bin/bash
# All containers of drill use the default profile

deployment=$(kubectl get deployment drill -n workshop -o json) || exit 1
jq -e '.spec.template.spec | .securityContext.seccompProfile.type as $pod
  | ([.containers[].name] | sort) == ["cooler", "drill"] and all(.containers[]; .image == "busybox:1.36" and .command == ["sleep", "86400"] and (.securityContext.seccompProfile.type // $pod) == "RuntimeDefault")' <<< "$deployment" || exit 1
kubectl rollout status deployment drill -n workshop --timeout=20s > /dev/null || exit 1
# Mode 2 means that the kernel filters the system calls of the process
for container in drill cooler; do
  [ "$(kubectl exec deployment/drill -n workshop -c $container -- grep '^Seccomp:' /proc/self/status | tr -dc 0-9)" = 2 ] || exit 1
done
