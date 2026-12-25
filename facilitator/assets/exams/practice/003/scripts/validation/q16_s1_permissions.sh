#!/bin/bash
# The files can only be read by their owner

cd /tmp/exam/cis/node || exit 1
for file in etc/kubernetes/manifests/etcd.yaml etc/kubernetes/admin.conf var/lib/kubelet/config.yaml; do [ -s $file ] && [ -z "$(find $file -perm /177)" ] || exit 1; done
