#!/bin/bash
# Question 18: Forward a zone to another DNS server

kubectl get configmap coredns -n kube-system -o json | jq '{apiVersion, kind, metadata: {name: "coredns-original", namespace: "kube-system"}, data}' | kubectl apply -f -
image=$(kubectl get deployment coredns -n kube-system -o jsonpath='{.spec.template.spec.containers[0].image}')
kubectl create namespace corp
kubectl apply -f - <<EOF
apiVersion: v1
kind: ConfigMap
metadata: {name: corp-dns, namespace: corp}
data:
  Corefile: |
    corp.example:1053 {
        hosts {
            10.20.30.40 intranet.corp.example
            10.20.30.41 files.corp.example
        }
        errors
    }
---
apiVersion: apps/v1
kind: Deployment
metadata: {name: corp-dns, namespace: corp}
spec:
  replicas: 1
  selector: {matchLabels: {app: corp-dns}}
  template:
    metadata: {labels: {app: corp-dns}}
    spec:
      containers:
        - name: dns
          image: $image
          args: [-conf, /etc/corp-dns/Corefile]
          volumeMounts: [{name: config, mountPath: /etc/corp-dns}]
      volumes: [{name: config, configMap: {name: corp-dns}}]
---
apiVersion: v1
kind: Service
metadata: {name: corp-dns, namespace: corp}
spec:
  selector: {app: corp-dns}
  ports:
    - {name: dns, protocol: UDP, port: 53, targetPort: 1053}
    - {name: dns-tcp, protocol: TCP, port: 53, targetPort: 1053}
EOF
kubectl run probe -n corp --image=busybox:1.36 --restart=Never -- sleep 86400
kubectl wait pods --all -n corp --for=condition=Ready --timeout=90s
