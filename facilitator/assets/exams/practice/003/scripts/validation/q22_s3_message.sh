#!/bin/bash
# Priority and message are correct

rule=$(awk '/^- /{show = /rule: *["'"'"']?Package manager in container/} show' /tmp/exam/falco/rules.yaml); [ -n "$rule" ] || exit 1
grep -qiE 'priority: *["'"'"']?WARNING' <<< "$rule" || exit 1
for field in %k8s.pod.name %k8s.ns.name %proc.cmdline; do grep -qF "$field" <<< "$rule" || exit 1; done
