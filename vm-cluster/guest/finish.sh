#!/bin/bash
# Removes what every node needs for itself, and turns the virtual machine off.
# The SSH keys go as well, so this has to be the last connection.
cloud-init clean --machine-id --seed --logs
truncate -s0 /etc/machine-id
rm -f /etc/ssh/ssh_host_* /etc/netplan/*.yaml
fstrim / || true
sync
(sleep 1; poweroff) > /dev/null 2>&1 &
