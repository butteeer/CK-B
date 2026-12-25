#!/bin/bash
# The folder is mounted read-only

pod=$(kubectl annotate --local -f /tmp/exam/image-policy/kube-apiserver.yaml -o json checked=yes) || exit 1
jq -e '.spec as $spec | any($spec.containers[0].volumeMounts[]; (.mountPath | rtrimstr("/")) == "/etc/kubernetes/image-policy" and .readOnly == true and (.name as $name | any($spec.volumes[]; .name == $name and (.hostPath.path | rtrimstr("/")) == "/etc/kubernetes/image-policy")))' <<< "$pod"
