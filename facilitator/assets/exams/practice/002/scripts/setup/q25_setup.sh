#!/bin/bash
# Question 25: Send a few visitors to the new version

kubectl apply -f https://github.com/kubernetes-sigs/gateway-api/releases/download/v1.2.1/standard-install.yaml
kubectl wait crd gateways.gateway.networking.k8s.io httproutes.gateway.networking.k8s.io --for=condition=Established --timeout=60s
kubectl create namespace radio
kubectl create service clusterip player -n radio --tcp=80
kubectl create service clusterip player-next -n radio --tcp=80
kubectl apply -f - <<'EOF'
apiVersion: gateway.networking.k8s.io/v1
kind: GatewayClass
metadata: {name: edge}
spec: {controllerName: example.com/edge}
---
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata: {name: radio, namespace: radio}
spec:
  gatewayClassName: edge
  listeners: [{name: http, protocol: HTTP, port: 80}]
---
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata: {name: player, namespace: radio}
spec:
  parentRefs: [{name: radio}]
  hostnames: [radio.example]
  rules: [{backendRefs: [{name: player, port: 80}]}]
EOF
