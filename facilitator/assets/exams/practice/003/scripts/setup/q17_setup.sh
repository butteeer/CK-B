#!/bin/bash
# Question 17: Change the key that encrypts Secrets

mkdir -p /tmp/exam/encryption && cd /tmp/exam/encryption
old=$(openssl rand -base64 32)
cat > config.yaml <<EOF
apiVersion: apiserver.config.k8s.io/v1
kind: EncryptionConfiguration
resources:
  - resources:
      - secrets
    providers:
      - identity: {}
      - aescbc:
          keys:
            - name: key-2025
              secret: $old
EOF
echo "$old" > /tmp/exam/.old-key
