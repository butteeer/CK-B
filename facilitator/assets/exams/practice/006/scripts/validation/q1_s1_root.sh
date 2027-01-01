#!/bin/bash
# root cannot log in, also not with a key

. "$(dirname "$0")/ssh.sh"
works || { echo "admin cannot log in with a key any more"; exit 1; }
[ "$(setting permitrootlogin)" = no ] || { echo "The saved settings still allow root to log in"; exit 1; }
if login root true; then echo "root can still log in"; exit 1; fi
