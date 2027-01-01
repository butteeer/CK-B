#!/bin/bash
# Closed for everybody else, while the team can work

docker exec -i server01 bash -s <<'EOF'
cd / || exit 1
dir=/srv/projects/brochure
as() { runuser -u "$1" -- bash -c "$2" 2> /dev/null; }
as jonas "test -w $dir/text.md" || { echo "The team cannot work yet"; exit 1; }
as guest "ls $dir || cat $dir/text.md || cat $dir/drafts/colors.md" > /dev/null && { echo "guest can look into the folder"; exit 1; }
exit 0
EOF
