#!/bin/bash
# One command, and the private key stays on the terminal

[ "$(timeout 15 ssh -o BatchMode=yes -o ConnectTimeout=5 db01 'hostname; whoami' | tr '\n' ' ')" = 'db01 admin ' ] || { echo "ssh db01 does not work"; exit 1; }
if docker exec bastion grep -rlsE 'BEGIN .*PRIVATE KEY' /home /root /tmp | grep -q .; then echo "There is a private key on the jump host"; exit 1; fi
