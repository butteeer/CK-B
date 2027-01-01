#!/bin/bash
# Both members can change the files that exist, and those that the other one creates

docker exec -i server01 bash -s <<'EOF'
cd /srv/projects/brochure || exit 1
as() { runuser -u "$1" -- bash -c "umask 022; $2"; }
trap 'rm -rf /srv/projects/brochure/drafts/practice-check /srv/projects/brochure/practice-check.txt' EXIT
as jonas "test -w text.md -a -w drafts/colors.md" || { echo "jonas cannot change the files of amira"; exit 1; }
as amira "echo a > practice-check.txt && mkdir drafts/practice-check && echo a > drafts/practice-check/new" || { echo "amira cannot create files"; exit 1; }
as jonas "echo b >> practice-check.txt && echo b >> drafts/practice-check/new && echo c > drafts/practice-check/second" || { echo "jonas cannot change new files of amira"; exit 1; }
as amira "echo c >> drafts/practice-check/second" || { echo "amira cannot change new files of jonas"; exit 1; }
[ "$(stat -c %G practice-check.txt drafts/practice-check/second | sort -u)" = design ] || { echo "New files do not belong to the group design"; exit 1; }
EOF
