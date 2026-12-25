#!/bin/bash
# The overlay can be built, and the base is unchanged

cd /tmp/exam/kustomize || exit 1
md5sum -c --status /tmp/exam/.kustomize-base || exit 1
built=$(kubectl kustomize overlays/production) || exit 1
grep -q 'image: nginx:1.27-alpine' <<< "$built" && grep -q 'replicas: 3' <<< "$built"
