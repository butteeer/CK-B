#!/bin/bash
# The files with the text of Tuesday

docker exec -i server01 bash -s <<'EOF'
cd /srv/notes || exit 1
check() { [ "$(cat "$1")" = "$2" ] || { echo "$1 is not the version of Tuesday"; exit 1; }; }
check plan.txt 'Plan, Tuesday'
check monday.txt 'Meeting on Monday'
check ideas/garden.txt 'Garden'
check ideas/tuesday.txt 'Meeting on Tuesday'
EOF
