#!/bin/bash
# Everything except the one folder

docker exec -i server01 bash -s <<'EOF'
list=$(tar -tzf /backup/website.tar.gz) || { echo "The archive is missing or damaged"; exit 1; }
for file in index.html .settings docs/cache/about.html images/logo.png; do
  grep -qxF "website/$file" <<< "$list" || { echo "website/$file is missing"; exit 1; }
done
grep -q '^website/cache/.' <<< "$list" && { echo "The cache is in the archive"; exit 1; }
exit 0
EOF
