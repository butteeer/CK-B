#!/bin/bash
exec >> /proc/1/fd/1 2>&1

# cleanup-exam-env.sh
# 
# This script cleans up the exam environment on the jumphost.
# It removes all resources created during the exam to prepare for a new exam.
#
# Usage: cleanup-exam-env.sh
#
# Example: cleanup-exam-env.sh

# Log function with timestamp
log() {
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1"
}

log "Starting exam environment cleanup"

# The exam can be ended while it is still being set up. The setup would go on and leave new files.
pkill -KILL -f prepare-exam-env
pkill -KILL -f prepare-question-env
pkill -KILL -f virtual-machines
pkill -KILL -f /tmp/exam-assets/scripts/setup/

log "Cleaning up cluster $CLUSTER_NAME"
ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null candidate@k8s-api-server "env-cleanup $CLUSTER_NAME"

log "Turning off the virtual machines"
virtual-machines stop

#cleanup docker env
log "Cleaning up docker environment"
# Prune skips running containers. They would keep their names and ports in the next exam.
docker ps -aq | xargs -r docker rm -f
docker system prune -a --volumes -fa
docker network prune -fa
docker image prune -fa

# Answers and files that are left would show up in the next exam, and could even score points
log "Removing files and programs of the exam"
reset-machine

log "Exam environment cleanup completed successfully"
exit 0 