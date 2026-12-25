#!/bin/bash
# Question 35: Undo a Helm upgrade and scale the release

mkdir -p /tmp/exam/helm/webshop/templates
cat > /tmp/exam/helm/webshop/Chart.yaml <<'EOF'
apiVersion: v2
name: webshop
description: A small web application
version: 0.1.0
appVersion: "1.27"
EOF
cat > /tmp/exam/helm/webshop/values.yaml <<'EOF'
replicas: 1
image:
  repository: nginx
  tag: latest
greeting: Hello
EOF
cat > /tmp/exam/helm/webshop/templates/app.yaml <<'EOF'
apiVersion: v1
kind: ConfigMap
metadata:
  name: {{ .Release.Name }}
data:
  index.html: {{ .Values.greeting | quote }}
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: {{ .Release.Name }}
spec:
  replicas: {{ .Values.replicas }}
  selector:
    matchLabels:
      app: {{ .Release.Name }}
  template:
    metadata:
      labels:
        app: {{ .Release.Name }}
    spec:
      containers:
        - name: web
          image: "{{ .Values.image.repository }}:{{ .Values.image.tag }}"
          volumeMounts:
            - name: page
              mountPath: /usr/share/nginx/html
      volumes:
        - name: page
          configMap:
            name: {{ .Release.Name }}
EOF
kubectl create namespace webshop
helm install webshop /tmp/exam/helm/webshop -n webshop --set replicas=2 --set image.tag=1.27-alpine --set greeting='Welcome to the shop'
helm upgrade webshop /tmp/exam/helm/webshop -n webshop --set replicas=2 --set image.tag=1.27-alpin
