#!/bin/bash
# First program of a practice server: starts the scheduler and the SSH server
mkdir -p /run/sshd
ssh-keygen -A > /dev/null
cron
exec /usr/sbin/sshd -D -e
