#!/bin/bash
# Test the running SSH server and the saved settings of server01

login() { local user=$1; shift; timeout 10 ssh -o BatchMode=yes -o ConnectTimeout=5 "$user@server01" "$@" 2> /dev/null; }
works() { [ "$(login admin whoami)" = admin ]; }
setting() { docker exec server01 /usr/sbin/sshd -T 2> /dev/null | awk -v name="$1" '$1 == name {print $2}'; }
