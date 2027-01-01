#!/bin/bash
# Options and commands of the partner

options=(-i /tmp/exam/partner/key -o BatchMode=yes -o ConnectTimeout=5 -o IdentitiesOnly=yes)
transfer() { timeout 15 sftp "${options[@]}" -b - partner@server01 2>&1; }
admin_works() { [ "$(timeout 10 ssh -o BatchMode=yes -o ConnectTimeout=5 admin@server01 whoami)" = admin ]; }
