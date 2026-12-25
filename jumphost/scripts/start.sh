#!/bin/bash
# Starts SSH and Docker when the container starts

# Docker can only limit the CPU and memory of containers when no process is left in
# the top cgroup of this machine. So move all processes one level down first.
if [ -f /sys/fs/cgroup/cgroup.controllers ]; then
  mkdir -p /sys/fs/cgroup/main
  for pid in $(cat /sys/fs/cgroup/cgroup.procs); do
    echo "$pid" > /sys/fs/cgroup/main/cgroup.procs
  done 2> /dev/null
  for controller in $(cat /sys/fs/cgroup/cgroup.controllers); do
    echo "+$controller" > /sys/fs/cgroup/cgroup.subtree_control
  done 2> /dev/null
fi

service ssh start

# Left behind when the container was stopped, and Docker does not start with them
rm -f /var/run/docker.pid /var/run/docker/containerd/containerd.pid
dockerd &
exec tail -f /dev/null
