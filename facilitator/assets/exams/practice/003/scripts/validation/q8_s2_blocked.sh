#!/bin/bash
# Other images are rejected in production

run() { kubectl run "check-$RANDOM" --dry-run=server "$@" 2>&1; }
run -n production --image=nginx:1.27-alpine | grep -q trusted-images || exit 1
run -n production --image=registry.k8s.io.evil.example/pause:3.9 | grep -q trusted-images
