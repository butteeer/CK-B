#!/bin/bash
# Question 30: Only deploy what the publisher has signed

kubectl create namespace release
mkdir -p /tmp/exam/release && cd /tmp/exam/release
for key in publisher stranger; do openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:2048 -out /tmp/exam/.$key.key 2> /dev/null; done
openssl pkey -in /tmp/exam/.publisher.key -pubout -out publisher.pub
versions=($(printf '%s\n' v1.4.0 v1.4.1 v1.4.2 | shuf)); genuine=${versions[0]}; changed=${versions[1]}; foreign=${versions[2]}
for version in "${versions[@]}"; do
cat > notes-$version.yaml <<EOF
apiVersion: apps/v1
kind: Deployment
metadata:
  name: notes
  namespace: release
  labels:
    version: $version
spec:
  replicas: 1
  selector:
    matchLabels:
      app: notes
  template:
    metadata:
      labels:
        app: notes
        version: $version
    spec:
      containers:
        - name: notes
          image: nginx:1.27-alpine
          env:
            - name: UPDATE_SERVER
              value: https://updates.notes.example
EOF
key=publisher; [ $version = $foreign ] && key=stranger
openssl dgst -sha256 -sign /tmp/exam/.$key.key -out notes-$version.yaml.sig notes-$version.yaml
done
sed -i 's#updates.notes.example#updates.n0tes.example#' notes-$changed.yaml
rm /tmp/exam/.publisher.key /tmp/exam/.stranger.key
echo "$genuine" > /tmp/exam/.genuine
