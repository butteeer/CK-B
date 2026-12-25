#!/bin/bash
# Question 32: Read the logs of a container that crashed

mkdir -p /tmp/exam/exports
kubectl create namespace exports
code=$(openssl rand -hex 4)
kubectl apply -f - <<EOF
apiVersion: v1
kind: Pod
metadata: {name: exporter, namespace: exports}
spec:
  containers:
    - name: app
      image: busybox:1.36
      command: [sh, -c, 'i=1; while [ \$i -le 40 ]; do case \$i in 7|19|20|33) echo "WARN  row \$i has no date, skipped";; *) echo "INFO  exported row \$i";; esac; i=\$((i + 1)); done; exec sleep 86400']
    - name: uploader
      image: busybox:1.36
      command: [sh, -c, 'if [ -e /state/seen ]; then echo "uploader started"; exec sleep 86400; fi; touch /state/seen; echo "uploader started"; echo "FATAL no space left in bucket exports-$code"; exit 1']
      volumeMounts: [{name: state, mountPath: /state}]
  volumes: [{name: state, emptyDir: {}}]
EOF
kubectl wait pod exporter -n exports --for=jsonpath='{.status.containerStatuses[1].restartCount}'=1 --timeout=60s
kubectl wait pod exporter -n exports --for=condition=Ready --timeout=60s
