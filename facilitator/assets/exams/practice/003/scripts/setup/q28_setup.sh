#!/bin/bash
# Question 28: Take away rights that lead to more rights

kubectl apply -f - <<'EOF'
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata: {name: helpdesk}
aggregationRule: {clusterRoleSelectors: [{matchLabels: {company.example/part-of: helpdesk}}]}
rules: []
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata: {name: support-pods, labels: {company.example/part-of: helpdesk}}
rules:
  - {apiGroups: [''], resources: [pods, pods/log, events], verbs: [get, list, watch]}
  - {apiGroups: [''], resources: [pods], verbs: [delete]}
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata: {name: support-roles, labels: {company.example/part-of: helpdesk}}
rules:
  - {apiGroups: [rbac.authorization.k8s.io], resources: [roles, rolebindings], verbs: [get, list, watch, create, escalate]}
  - {apiGroups: [rbac.authorization.k8s.io], resources: [clusterroles], verbs: [bind]}
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata: {name: support-accounts, labels: {company.example/part-of: helpdesk}}
rules:
  - {apiGroups: [''], resources: [serviceaccounts], verbs: [get, list, watch, impersonate]}
  - {apiGroups: [''], resources: [serviceaccounts/token], verbs: [create]}
  - {apiGroups: [''], resources: [users, groups], verbs: [impersonate]}
EOF
kubectl create clusterrolebinding helpdesk --clusterrole=helpdesk --group=helpdesk
sleep 2
