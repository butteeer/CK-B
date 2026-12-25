#!/bin/bash
# Question 27: Replace a token that never expires

mkdir -p /tmp/exam/tokens
kubectl create namespace deploy-bot
kubectl create serviceaccount deployer -n deploy-bot
kubectl create role deployer -n deploy-bot --verb=get,list,patch --resource=deployments.apps
kubectl create rolebinding deployer -n deploy-bot --role=deployer --serviceaccount=deploy-bot:deployer
kubectl create secret generic chat-webhook -n deploy-bot --from-literal=url=https://chat.example/hooks/deployments
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Secret
metadata: {name: deployer-login, namespace: deploy-bot, annotations: {kubernetes.io/service-account.name: deployer}}
type: kubernetes.io/service-account-token
EOF
kubectl wait secret deployer-login -n deploy-bot --for=jsonpath='{.data.token}' --timeout=30s
kubectl get secret deployer-login -n deploy-bot -o jsonpath='{.data.token}' > /tmp/exam/.old-token
kubectl get serviceaccount deployer -n deploy-bot -o jsonpath='{.metadata.uid}' > /tmp/exam/.deployer-uid
