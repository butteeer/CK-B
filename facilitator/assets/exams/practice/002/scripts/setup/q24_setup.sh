#!/bin/bash
# Question 24: Move an Ingress to the Gateway API

kubectl apply -f https://github.com/kubernetes-sigs/gateway-api/releases/download/v1.2.1/standard-install.yaml
kubectl wait crd gateways.gateway.networking.k8s.io httproutes.gateway.networking.k8s.io --for=condition=Established --timeout=60s
kubectl create namespace booking
work=$(mktemp -d)
openssl req -x509 -newkey rsa:2048 -nodes -days 365 -keyout $work/tls.key -out $work/tls.crt -subj /CN=booking.example -addext subjectAltName=DNS:booking.example 2> /dev/null
kubectl create secret tls booking-tls -n booking --cert=$work/tls.crt --key=$work/tls.key
rm -r "$work"
kubectl create service clusterip web -n booking --tcp=80
kubectl create service clusterip api -n booking --tcp=8080
kubectl create ingress booking -n booking --class=traefik --rule='booking.example/*=web:80,tls=booking-tls' --rule='booking.example/api*=api:8080,tls=booking-tls'
kubectl apply -f - <<'EOF'
apiVersion: gateway.networking.k8s.io/v1
kind: GatewayClass
metadata: {name: edge}
spec: {controllerName: example.com/edge}
EOF
