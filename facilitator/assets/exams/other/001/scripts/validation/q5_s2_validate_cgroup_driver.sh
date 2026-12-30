#!/bin/bash
# Validate script for Question 5, Step 2: Check if Docker accepts the file with the systemd cgroup driver.
# This machine has no systemd, so Docker can't run with this driver here.

CONFIG=/etc/docker/daemon.json

if ! jq -e 'any(."exec-opts"[]?; . == "native.cgroupdriver=systemd")' "$CONFIG" &> /dev/null; then
  echo "❌ exec-opts in $CONFIG does not list native.cgroupdriver=systemd"
  exit 1
fi

if ! dockerd --validate --config-file="$CONFIG"; then
  echo "❌ Docker does not accept $CONFIG"
  exit 1
fi

if ! docker info &> /dev/null; then
  echo "❌ Docker is not running"
  exit 1
fi

echo "✅ Docker accepts the configuration and is still running"
exit 0
