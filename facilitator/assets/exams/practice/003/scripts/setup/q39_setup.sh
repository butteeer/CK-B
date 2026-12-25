#!/bin/bash
# Question 39: Harden the settings of a container engine

mkdir -p /tmp/exam/engine
cat > /tmp/exam/engine/daemon.json <<'EOF'
{
  "data-root": "/var/lib/docker",
  "icc": true,
  "insecure-registries": ["0.0.0.0/0"],
  "live-restore": false,
  "log-driver": "json-file",
  "max-concurrent-downloads": 5
}
EOF
