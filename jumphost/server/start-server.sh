#!/bin/bash
# First program of a practice server: starts the scheduler and the SSH server.
# It keeps running without them, so that users can stop or restart both.
mkdir -p /run/sshd
ssh-keygen -A > /dev/null
cron
/usr/sbin/sshd

# Wait for ever, without another program in the list of processes
exec 3<> <(:)
while true; do read -r -t 3600 -u 3; done
