#!/bin/bash
# worker1 enforces the profile, also after a restart

. "$(dirname "$0")/../vm.sh"
on worker1 <<'EOF'
grep -qx 'gallery-readonly (enforce)' /sys/kernel/security/apparmor/profiles || exit 1
# Profiles in this folder are loaded when the machine starts
for file in $(grep -rl gallery-readonly /etc/apparmor.d); do
  apparmor_parser -N "$file" 2> /dev/null | grep -qx gallery-readonly && exit 0
done
exit 1
EOF
