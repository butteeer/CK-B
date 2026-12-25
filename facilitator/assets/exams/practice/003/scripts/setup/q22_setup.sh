#!/bin/bash
# Question 22: Write a Falco rule

mkdir -p /tmp/exam/falco
cat > /tmp/exam/falco/rules.yaml <<'EOF'
# A new program has started
- macro: spawned_process
  condition: evt.type in (execve, execveat)

# It runs in a container, not directly on the node
- macro: container
  condition: container.id != host

- list: shells
  items: [sh, bash, ash]

- rule: Shell in container
  desc: Somebody has opened a shell in a container
  condition: spawned_process and container and proc.name in (shells) and proc.tty != 0
  output: Shell started (pod=%k8s.pod.name namespace=%k8s.ns.name command=%proc.cmdline)
  priority: NOTICE
EOF
