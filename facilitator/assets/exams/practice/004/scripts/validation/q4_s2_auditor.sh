#!/bin/bash
# May read everything, also new files, but change nothing

docker exec -i server01 bash -s <<'EOF'
cd /srv/projects/brochure || exit 1
as() { runuser -u "$1" -- bash -c "umask 022; $2" 2> /dev/null; }
trap 'rm -rf /srv/projects/brochure/drafts/practice-check' EXIT
id -nG auditor | grep -qw design && { echo "auditor is in the group design"; exit 1; }
as amira "mkdir drafts/practice-check && echo a > drafts/practice-check/new"
as auditor "cat text.md drafts/colors.md && ls drafts" > /dev/null || { echo "auditor cannot read the files"; exit 1; }
as auditor "cat drafts/practice-check/new" > /dev/null || { echo "auditor cannot read new files"; exit 1; }
as auditor "echo x >> text.md || echo x >> drafts/practice-check/new || touch drafts/practice-check/x" && { echo "auditor can change files"; exit 1; }
exit 0
EOF
