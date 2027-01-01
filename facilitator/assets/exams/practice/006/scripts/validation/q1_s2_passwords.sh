#!/bin/bash
# Passwords are not accepted any more, neither directly nor as a question of the server

. "$(dirname "$0")/ssh.sh"
works || { echo "admin cannot log in with a key any more"; exit 1; }
[ "$(setting passwordauthentication) $(setting kbdinteractiveauthentication)" = 'no no' ] || { echo "The saved settings still allow passwords"; exit 1; }
offered=$(ssh -v -o BatchMode=yes -o PreferredAuthentications=none -o ConnectTimeout=5 lena@server01 2>&1 | grep -m 1 'Authentications that can continue')
case $offered in
  *password* | *keyboard-interactive* | '') echo "The running server offers: $offered"; exit 1 ;;
esac
