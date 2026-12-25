#!/bin/bash
# Question 29: Find out who blocks new Pods

kubectl create namespace intake
kubectl create namespace guard
kubectl apply -f - <<'EOF'
apiVersion: admissionregistration.k8s.io/v1
kind: ValidatingWebhookConfiguration
metadata: {name: guard-image-check}
webhooks:
  - name: images.guard.example
    failurePolicy: Fail
    sideEffects: None
    admissionReviewVersions: [v1]
    timeoutSeconds: 2
    clientConfig: {service: {name: image-check, namespace: guard, path: /check}}
    rules: [{apiGroups: [''], apiVersions: [v1], operations: [CREATE], resources: [pods]}]
    namespaceSelector: {matchLabels: {kubernetes.io/metadata.name: intake}}
---
apiVersion: admissionregistration.k8s.io/v1
kind: ValidatingWebhookConfiguration
metadata: {name: billing-labels}
webhooks:
  - name: labels.billing.example
    failurePolicy: Ignore
    sideEffects: None
    admissionReviewVersions: [v1]
    timeoutSeconds: 2
    clientConfig: {service: {name: label-check, namespace: billing, path: /check}}
    rules: [{apiGroups: [''], apiVersions: [v1], operations: [CREATE], resources: [pods]}]
    namespaceSelector: {matchLabels: {kubernetes.io/metadata.name: billing}}
EOF
kubectl create deployment intake -n intake --image=nginx:1.27-alpine --replicas=2
sleep 2
