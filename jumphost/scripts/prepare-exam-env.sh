#!/bin/bash
# The facilitator reads the steps from the original output, everything else goes to the log.
# Programs that keep running must not inherit it (3>&-), or this command never ends for the facilitator.
exec 3>&1 >> /proc/1/fd/1 2>&1

step() {
  echo "STEP $*" >&3
}


# Log function with timestamp
log() {
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1"
}

# Set defaults
NUMBER_OF_NODES=${1:-1}
EXAM_ID=${2:-""}
# Only set when practicing a single question
QUESTION_ID=${3:-""}
# Only set when this question needs virtual machines: the state in which they start
MACHINES=${4:-""}

echo "Exam ID: $EXAM_ID"
echo "Number of nodes: $NUMBER_OF_NODES"

#check docker is running
if ! docker info > /dev/null 2>&1; then
  log "Docker is not running"
  log "Attempting to start docker"
  dockerd 3>&- &
  sleep 5
  #check docker is running 3 times with 5 second interval
  for i in {1..3}; do
    if docker info > /dev/null 2>&1; then
      log "Docker started successfully"
      break
    fi
    log "Docker failed to start, retrying..."
    sleep 5
  done
fi

log "Starting exam environment preparation with $NUMBER_OF_NODES node(s)"

# Validate input
if ! [[ "$NUMBER_OF_NODES" =~ ^[0-9]+$ ]]; then
  log "ERROR: Number of nodes must be a positive integer"
  exit 1
fi

# The cleanup of the session before this one can have failed
reset-machine

# Only one cluster runs at a time. The one before can be of the other kind.
if [ -n "$MACHINES" ]; then
  ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null candidate@k8s-api-server "env-cleanup $CLUSTER_NAME"
  exec prepare-question-env "$EXAM_ID" "$QUESTION_ID" "$MACHINES" >&3 3>&-
fi
virtual-machines stop

# Setup kind cluster
step cluster
ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null candidate@k8s-api-server "env-setup $NUMBER_OF_NODES $CLUSTER_NAME"

if [ -n "$QUESTION_ID" ]; then
  exec prepare-question-env "$EXAM_ID" "$QUESTION_ID" >&3 3>&-
fi

step connect

#Pull assets from URL
curl facilitator:3000/api/v1/exams/$EXAM_ID/assets -o assets.tar.gz

mkdir -p /tmp/exam-assets
#Unzip assets
tar -xzvf assets.tar.gz -C /tmp/exam-assets    

#Remove assets.tar.gz
rm assets.tar.gz

#make every file in /tmp/exam-assets executable
find /tmp/exam-assets -type f -exec chmod +x {} \;

echo "Exam assets downloaded and prepared successfully" 

export KUBECONFIG=/home/candidate/.kube/kubeconfig

sleep 5

#wait till api-server is ready
while ! kubectl get nodes > /dev/null 2>&1; do
  log "API server is not ready, retrying..."
  sleep 5
done

echo "API server is ready"

#Run setup scripts
scripts=(/tmp/exam-assets/scripts/setup/q*_setup*.sh)
for i in "${!scripts[@]}"; do
  step question "$i" "${#scripts[@]}"
  # Without its setup, a question could not be solved, or it would give points for nothing
  if ! "${scripts[$i]}" 3>&-; then
    log "ERROR: $(basename "${scripts[$i]}") failed"
    exit 1
  fi
done

log "Exam environment preparation completed successfully"
exit 0 