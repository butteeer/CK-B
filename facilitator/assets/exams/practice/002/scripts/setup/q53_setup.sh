#!/bin/bash
# Question 53: Give one Pod its own DNS settings

kubectl create namespace tools
kubectl create service clusterip hammer -n tools --tcp=80
