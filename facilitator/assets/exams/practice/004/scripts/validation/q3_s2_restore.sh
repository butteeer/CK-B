#!/bin/bash
# Unpacked, it must be the same as the original

docker exec -i server01 bash -s <<'EOF'
list() {
  cd "$1" || return
  find . -path ./cache -prune -o -printf '%p %M %U:%G\n' | sort
  find . -path ./cache -prune -o -type f -exec sha256sum {} + | sort
}
mkdir -p /tmp/practice-check; trap 'rm -rf /tmp/practice-check' EXIT
tar -C /tmp/practice-check -xzpf /backup/website.tar.gz --same-owner || { echo "The archive cannot be unpacked"; exit 1; }
[ -f /tmp/practice-check/website/index.html ] || { echo "The paths in the archive do not start with website/"; exit 1; }
diff <(list /srv/website) <(list /tmp/practice-check/website) || { echo "Files, owners or rights differ"; exit 1; }
EOF
