#!/bin/bash
# Question 39: Give an operator the rights it needs

kubectl create namespace notes-system
kubectl create namespace office
kubectl apply -f - <<'EOF'
apiVersion: apiextensions.k8s.io/v1
kind: CustomResourceDefinition
metadata: {name: notes.office.example}
spec:
  group: office.example
  scope: Namespaced
  names: {plural: notes, singular: note, kind: Note}
  versions:
    - name: v1
      served: true
      storage: true
      schema: {openAPIV3Schema: {type: object, properties: {spec: {type: object, properties: {text: {type: string}}}}}}
---
apiVersion: v1
kind: ServiceAccount
metadata: {name: notes-operator, namespace: notes-system}
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata: {name: notes-operator}
rules:
  - {apiGroups: [notes.example], resources: [notes], verbs: [get, list]}
  - {apiGroups: [''], resources: [configmaps], verbs: [get, list]}
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata: {name: notes-operator}
roleRef: {apiGroup: rbac.authorization.k8s.io, kind: ClusterRole, name: notes-operator}
subjects: [{kind: ServiceAccount, name: notes-operator, namespace: notes-system}]
---
apiVersion: v1
kind: ConfigMap
metadata: {name: notes-operator, namespace: notes-system}
data:
  run.sh: |
    api=https://kubernetes.default.svc; account=/var/run/secrets/kubernetes.io/serviceaccount
    call() { curl -s -o /tmp/answer -w '%{http_code}' --cacert $account/ca.crt -H "Authorization: Bearer $(cat $account/token)" -H 'Content-Type: application/json' "$@"; }
    message() { sed -n 's/.*"message": "\(.*\)",*$/\1/p' /tmp/answer | head -1; }
    echo "operator started"
    while true; do
      code=$(call "$api/apis/office.example/v1/namespaces/office/notes?pretty=true")
      if [ "$code" != 200 ]; then echo "ERROR cannot list notes: $(message)"; sleep 3; continue; fi
      for name in $(sed -n 's/^ *"name": "\([^"]*\)".*/\1/p' /tmp/answer | sort -u); do
        code=$(call -X POST -d "{\"apiVersion\":\"v1\",\"kind\":\"ConfigMap\",\"metadata\":{\"name\":\"note-$name\"}}" "$api/api/v1/namespaces/office/configmaps?pretty=true")
        case $code in 201) echo "created ConfigMap note-$name";; 409) ;; *) echo "ERROR cannot create ConfigMap note-$name: $(message)";; esac
      done
      sleep 3
    done
---
apiVersion: apps/v1
kind: Deployment
metadata: {name: notes-operator, namespace: notes-system}
spec:
  replicas: 1
  selector: {matchLabels: {app: notes-operator}}
  template:
    metadata: {labels: {app: notes-operator}}
    spec:
      serviceAccountName: notes-operator
      containers:
        - name: operator
          image: curlimages/curl:8.11.1
          command: [sh, /operator/run.sh]
          volumeMounts: [{name: program, mountPath: /operator}]
      volumes: [{name: program, configMap: {name: notes-operator}}]
EOF
kubectl wait crd notes.office.example --for=condition=Established --timeout=30s
kubectl apply -f - <<'EOF'
apiVersion: office.example/v1
kind: Note
metadata: {name: welcome, namespace: office}
spec: {text: Hello}
EOF
kubectl rollout status deployment notes-operator -n notes-system --timeout=60s
