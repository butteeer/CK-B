#!/bin/bash
# Names can only be looked up in kube-system

policy=$(kubectl get networkpolicy orders-only -n shopfront -o json) || exit 1
jq -e '[.spec.egress[] | select(any(.to[]?; .namespaceSelector.matchLabels == {"kubernetes.io/metadata.name": "kube-system"}))] | length == 1 and ([.[0].ports[] | "\(.protocol // "TCP") \(.port)"] | sort) == ["TCP 53", "UDP 53"]' <<< "$policy"
