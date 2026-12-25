#!/bin/bash
# Question 31: Find the Pod that uses the most memory

mkdir -p /tmp/exam/workers
kubectl create namespace workers
colors=(amber blue green red)
hungry=${colors[RANDOM % 4]}
echo "$hungry" > /tmp/exam/.hungry-worker
kubectl create configmap start -n workers --from-literal=start.sh='size=6
case $(hostname) in worker-'"$hungry"'-*) size=90;; esac
dd if=/dev/zero of=/cache/data bs=1M count=$size 2> /dev/null
exec sleep 86400'
for color in "${colors[@]}"; do
kubectl apply -f - <<EOF
apiVersion: apps/v1
kind: Deployment
metadata: {name: worker-$color, namespace: workers}
spec:
  replicas: 1
  selector: {matchLabels: {app: worker-$color}}
  template:
    metadata: {labels: {app: worker-$color}}
    spec:
      containers:
        - name: worker
          image: busybox:1.36
          command: [sh, /start/start.sh]
          volumeMounts: [{name: start, mountPath: /start}, {name: cache, mountPath: /cache}]
      volumes: [{name: start, configMap: {name: start}}, {name: cache, emptyDir: {medium: Memory}}]
EOF
done
