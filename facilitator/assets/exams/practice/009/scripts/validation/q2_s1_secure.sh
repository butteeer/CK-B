#!/bin/bash
# The running SSH servers have the new rules, and nobody is locked out

fail() { echo "$*"; exit 1; }
login() { local user=$1 server=$2; shift 2; timeout 10 ssh -o BatchMode=yes -o ConnectTimeout=5 "$@" "$user@$server" whoami 2>&1; }
for server in web1 web2 web3; do
  [ "$(login admin $server)" = admin ] || fail "$server: admin cannot log in any more"
  [ "$(login maria $server)" = maria ] && fail "$server: maria is not in the group ssh-users, but can still log in"
  login nobody $server -o PreferredAuthentications=none | grep -q '(publickey)' || fail "$server: the running SSH server still offers passwords"
  settings=$(docker exec $server /usr/sbin/sshd -T 2> /dev/null)
  for setting in 'permitrootlogin no' 'passwordauthentication no' 'kbdinteractiveauthentication no' 'maxauthtries 3' 'allowgroups ssh-users'; do
    grep -qx "$setting" <<< "$settings" || fail "$server: the setting is not '$setting'"
  done
done
