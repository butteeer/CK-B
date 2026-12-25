#!/bin/bash
# Question 12: Replace a certificate that is about to expire

mkdir -p /tmp/exam/tls
kubectl create namespace checkout-tls
work=$(mktemp -d)
openssl req -x509 -newkey rsa:2048 -nodes -days 1 -keyout $work/tls.key -out $work/tls.crt -subj /CN=checkout.example -addext subjectAltName=DNS:checkout.example 2> /dev/null
kubectl create secret tls checkout-tls -n checkout-tls --cert=$work/tls.crt --key=$work/tls.key
rm -r "$work"
kubectl create deployment checkout -n checkout-tls --image=nginx:1.27-alpine
kubectl expose deployment checkout -n checkout-tls --port=80
kubectl create ingress checkout -n checkout-tls --class=traefik --rule='checkout.example/*=checkout:80,tls=checkout-tls'
