#!/bin/bash
# Question 4: Expose an application by its port name

kubectl create namespace catalog
kubectl create deployment catalog -n catalog --image=nginx:1.27-alpine --replicas=2
