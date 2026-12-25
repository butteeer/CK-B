#!/bin/bash
# Question 34: Judge manifests with Kubesec

mkdir -p /tmp/exam/kubesec && cd /tmp/exam/kubesec
names=(api mail worker); bad=${names[RANDOM % 3]}
for name in "${names[@]}"; do
cat > $name.yaml <<EOF
apiVersion: v1
kind: Pod
metadata:
  name: $name
spec:
$([ $name = $bad ] && printf '  hostPID: true\n')
  containers:
    - name: $name
      image: registry.k8s.io/pause:3.9
      resources:
        limits:
          cpu: 100m
          memory: 32Mi
      securityContext:
        runAsNonRoot: true
        runAsUser: 10001
$([ $name = $bad ] && printf '        capabilities:\n          add: ["SYS_ADMIN"]\n')
EOF
sed -i '/^$/d' $name.yaml
done
echo $bad > /tmp/exam/.critical
