#!/bin/bash
# Question 7: Protect a Secret against changes

kubectl create namespace payments
kubectl create secret generic api-key -n payments --from-literal=key=k3y-7741
