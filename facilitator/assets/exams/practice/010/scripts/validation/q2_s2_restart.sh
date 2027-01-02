#!/bin/bash
# No swap comes back after a restart of the machine

. "$(dirname "$0")/../vm.sh"
# Turns on everything that would be turned on at the start, and then turns it off again
on worker1 <<'EOF' || exit 1
[ -z "$(swapon --show --noheadings)" ] || exit 1
swapon -a 2> /dev/null
found=$(swapon --show --noheadings)
swapoff -a
[ -z "$found" ] && [ -z "$(systemctl list-unit-files --type=swap --state=enabled --no-legend)" ]
EOF
within 90 ready worker1
