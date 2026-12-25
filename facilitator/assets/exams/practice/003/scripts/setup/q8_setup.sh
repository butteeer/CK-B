#!/bin/bash
# Question 8: Only allow images from your registry

kubectl create namespace production
kubectl label namespace production images=trusted
