#!/bin/bash
# An empty Ansible project, and the servers for it

rm -rf /tmp/exam/ansible
mkdir -p /tmp/exam/ansible && cd /tmp/exam/ansible || exit 1
cat > ansible.cfg <<'EOF'
[defaults]
inventory = hosts
interpreter_python = auto_silent
pipelining = true
EOF

servers() {
  local name
  for name in "$@"; do practice-machines start "$name" & done
  wait
}
