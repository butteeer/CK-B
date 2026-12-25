#!/bin/bash
# Question 22: Repair an Ingress that answers with errors

kubectl create namespace blog
kubectl create deployment blog -n blog --image=nginx:1.27-alpine
kubectl expose deployment blog -n blog --port=8080 --target-port=80
kubectl apply -f - <<'EOF'
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata: {name: blog, namespace: blog}
spec:
  ingressClassName: nginx
  rules:
    - host: blog.example
      http:
        paths:
          - path: /
            pathType: Exact
            backend: {service: {name: blog, port: {number: 80}}}
EOF
kubectl run client -n blog --image=busybox:1.36 --restart=Never -- sleep 86400
kubectl wait pods --all -n blog --for=condition=Ready --timeout=90s
