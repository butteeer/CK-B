#!/bin/bash
# The image is set with the field images

kubectl create --dry-run=client -o json -f /tmp/exam/kustomize/base/service.yaml > /dev/null || exit 1
grep -qE '^images:' /tmp/exam/kustomize/overlays/production/kustomization.yaml && kubectl kustomize /tmp/exam/kustomize/overlays/production | grep -q 'image: nginx:1.27-alpine'
