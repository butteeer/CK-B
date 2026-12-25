#!/bin/bash
# Question 36: Repair a Helm chart

mkdir -p /tmp/exam/helm/reports/templates
cat > /tmp/exam/helm/reports/Chart.yaml <<'EOF'
apiVersion: v2
name: reports
description: A small web application
version: 0.1.0
appVersion: "1.27"
EOF
cat > /tmp/exam/helm/reports/values.yaml <<'EOF'
replicas: 1
image:
  repository: nginx
  tag: 1.27-alpine
resources:
  requests:
    memory: 32Mi
  limits:
    memory: 64Mi
settings:
  LANGUAGE: en
  PAGE_SIZE: 50
EOF
cat > /tmp/exam/helm/reports/templates/configmap.yaml <<'EOF'
apiVersion: v1
kind: ConfigMap
metadata:
  name: {{ .Release.Name }}
data:
  {{- range $name, $value := .Values.settings }}
  {{ $name }}: {{ $value }}
  {{- end }}
EOF
cat > /tmp/exam/helm/reports/templates/deployment.yaml <<'EOF'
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
        - name: reports
          image: "{{ .Values.image.name }}:{{ .Values.image.tag }}"
          envFrom:
            - configMapRef:
                name: {{ .Release.Name }}
          resources:
            {{ toYaml .Values.resources | indent 12 }}
EOF
kubectl create namespace reports
(cd /tmp/exam/helm/reports && md5sum values.yaml > /tmp/exam/.reports-values)
