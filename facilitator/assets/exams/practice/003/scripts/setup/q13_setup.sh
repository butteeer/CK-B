#!/bin/bash
# Question 13: Take rights away from users who are not signed in

kubectl create clusterrole status-page --verb=get,list --resource=pods,services
kubectl create clusterrolebinding status-page --clusterrole=status-page --group=system:unauthenticated
kubectl create clusterrolebinding status-page-internal --clusterrole=status-page --serviceaccount=default:default
