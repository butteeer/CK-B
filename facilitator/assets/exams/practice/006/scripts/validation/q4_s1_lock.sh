#!/bin/bash
# The fifth wrong password locks the account, for SSH and for sudo

. "$(dirname "$0")/pam.sh"
for service in sshd sudo; do
  try $service nnnnnn wrong wrong wrong wrong wrong right
  try $service nnnny wrong wrong wrong wrong right
done
