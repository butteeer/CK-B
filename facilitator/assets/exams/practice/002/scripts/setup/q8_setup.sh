#!/bin/bash
# Question 8: Combine settings and a password in one folder

kubectl create namespace combined
kubectl create configmap app-settings -n combined --from-literal=mode=production
kubectl create secret generic app-login -n combined --from-literal=password=blue-heron-42
