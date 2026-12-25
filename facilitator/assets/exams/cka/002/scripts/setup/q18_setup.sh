#!/bin/bash
set -e

# Create namespace
kubectl create namespace upgrade --dry-run=client -o yaml | kubectl apply -f -

# Create directory for rollout history
mkdir -p /tmp/exam

echo "Setup completed for Question 18" 