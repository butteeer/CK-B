#!/bin/bash
# The snapshot is complete and can be restored

. "$(dirname "$0")/../vm.sh"
on cp1 <<'EOF'
[ -s /opt/backup/cluster.db ] || exit 1
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
etcdutl snapshot restore /opt/backup/cluster.db --data-dir "$work/data" > /dev/null 2>&1 \
  && grep -aq /registry/namespaces/kube-system /opt/backup/cluster.db
EOF
