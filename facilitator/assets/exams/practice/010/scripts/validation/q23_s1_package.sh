#!/bin/bash
# The old program and its package are gone

. "$(dirname "$0")/../vm.sh"
on worker1 <<'EOF'
! dpkg-query -W -f '${db:Status-Status}' old-file-share 2> /dev/null | grep -qx installed || exit 1
curl -s -m 5 -o /dev/null http://127.0.0.1:2121
[ $? = 7 ]
EOF
