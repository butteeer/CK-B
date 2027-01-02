#!/bin/bash
# root cannot sign in over SSH, candidate still can

. "$(dirname "$0")/../vm.sh"
[ "$(on worker1 <<< 'sshd -T 2> /dev/null | grep -i "^permitrootlogin "')" = 'permitrootlogin no' ] || exit 1
# The running service has to know it, too
! ssh -n -q -o NumberOfPasswordPrompts=0 -o ConnectTimeout=5 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null root@worker1 true
