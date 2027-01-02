#!/bin/bash

# prepare-question-env.sh
#
# Prepares the running cluster for practicing a single question. Everything left
# over from an earlier question is removed first.
#
# Usage: prepare-question-env <exam id> <question id> [state of the virtual machines]
#   With a state, the question gets virtual machines instead of the running cluster.

EXAM_ID=$1
QUESTION_ID=$2
MACHINES=$3
# The facilitator reads the steps from the original output, everything else goes to the log.
# Programs that keep running must not inherit it (3>&-), or this command never ends for the facilitator.
exec 3>&1 >> /proc/1/fd/1 2>&1

export KUBECONFIG=/home/candidate/.kube/kubeconfig

step() {
  echo "STEP $*" >&3
}

log() {
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1"
}

fail() {
  log "ERROR: $1"
  exit 1
}

[[ "$QUESTION_ID" =~ ^[0-9]+$ ]] || fail "Question ID must be a number"

clean_this_machine() {
  # Programs that a question has started on this machine
  pkill -x etcd
  practice-machines remove

  # Files, Docker objects and Helm repositories on this machine
  find /tmp -mindepth 1 -maxdepth 1 ! -name '.*' ! -name exam-env ! -name 'ssh-*' -exec rm -rf {} +
  rm -rf /home/candidate/.config/helm /home/candidate/.cache/helm
  if docker info > /dev/null 2>&1; then
    docker ps -aq | xargs -r docker rm -f
    docker system prune -af --volumes
  fi
}

run_setup() {
  step question
  log "Preparing question $QUESTION_ID"
  mkdir -p /tmp/exam-assets
  curl -sf "facilitator:3000/api/v1/exams/$EXAM_ID/assets" | tar -xz -C /tmp/exam-assets || fail "Assets could not be downloaded"
  find /tmp/exam-assets -type f -exec chmod +x {} +

  # Question 1 has q1_setup.sh and sometimes also q1_setup_<something>.sh. Not every question needs one.
  shopt -s nullglob
  for script in /tmp/exam-assets/scripts/setup/q"${QUESTION_ID}"_setup*.sh; do
    log "Running $(basename "$script")"
    # Without its setup, a question could not be solved, or it would give points for nothing
    "$script" 3>&- || fail "$(basename "$script") failed"
  done

  log "Question $QUESTION_ID is ready"
}

if [ -n "$MACHINES" ]; then
  # They start from a saved state, so there is nothing to clean on them
  clean_this_machine
  virtual-machines start "$MACHINES" >&3 || fail "The virtual machines could not be started"
  run_setup
  exit 0
fi

step connect
for _ in $(seq 60); do
  kubectl get --raw /readyz > /dev/null 2>&1 && break
  sleep 3
done
kubectl get --raw /readyz > /dev/null 2>&1 || fail "API server is not ready"

step clean
log "Removing leftovers of earlier questions"

# Admission policies could block the cleanup and the setup of the next question
kubectl delete validatingadmissionpolicybinding,validatingwebhookconfiguration,mutatingwebhookconfiguration --all 2> /dev/null

# Some questions break the DNS Service on purpose, or change the configuration of CoreDNS. The setup keeps a copy of it.
kubectl patch service kube-dns -n kube-system -p '{"spec":{"selector":{"k8s-app":"kube-dns"}}}'
if original=$(kubectl get configmap coredns-original -n kube-system -o json 2> /dev/null); then
  jq '{apiVersion, kind, metadata: {name: "coredns", namespace: "kube-system"}, data}' <<< "$original" | kubectl apply -f -
  kubectl scale deployment coredns -n kube-system --replicas=1
  kubectl delete configmap coredns-original coredns-custom -n kube-system --ignore-not-found
  kubectl rollout restart deployment coredns -n kube-system
  kubectl rollout status deployment coredns -n kube-system --timeout=60s
fi

# Names of cluster-wide objects of one type that belong neither to Kubernetes nor to k3s
added() {
  kubectl get "$1" -o json 2> /dev/null | jq -r '
    .items[] | .metadata
    | select(.labels["kubernetes.io/bootstrapping"] == null)
    | select(.annotations["meta.helm.sh/release-namespace"] != "kube-system")
    | select([(.annotations // {} | keys[]) | startswith("objectset.rio.cattle.io")] | any | not)
    | select(.name | test("^(system[:-]|k3s-|helm-kube-system|local-path|traefik|clustercidrs)|(cattle|traefik|k3s\\.cattle)\\.io$") | not)
    | select((.name | test("\\.networking\\.k8s\\.io$") | not) or .annotations["kubectl.kubernetes.io/last-applied-configuration"] != null)
    | .name'
}

# An object can wait for an operator that does not exist any more. Then its namespace could not be deleted.
for type in $(added customresourcedefinition); do
  kubectl get "$type" -A -o json | jq -r '.items[].metadata | select(.finalizers) | "\(.namespace // "default") \(.name)"' \
    | while read -r ns name; do kubectl patch "$type" "$name" -n "$ns" --type=merge -p '{"metadata":{"finalizers":null}}'; done
done

namespaces=$(kubectl get ns -o name | grep -vE '^namespace/(default|kube-.*)$')
for ns in $namespaces; do
  kubectl delete pods --all -n "${ns#namespace/}" --force --grace-period=0 2> /dev/null &
done
wait
if [ -n "$namespaces" ]; then
  kubectl delete $namespaces --timeout=120s || fail "Namespaces could not be removed"
fi

# Kubernetes owns these three objects in the default namespace
kubectl delete all,configmap,secret,pvc,ingress,networkpolicy,role,rolebinding,serviceaccount,resourcequota,limitrange,poddisruptionbudget \
  -n default --force --grace-period=0 --ignore-not-found \
  --field-selector 'metadata.name!=kubernetes,metadata.name!=kube-root-ca.crt,metadata.name!=default' 2> /dev/null

# Cluster-wide objects. The types come last, because deleting a type also deletes its objects.
for type in persistentvolume storageclass clusterrole clusterrolebinding priorityclass runtimeclass certificatesigningrequest \
  validatingadmissionpolicybinding validatingadmissionpolicy gatewayclass customresourcedefinition; do
  added "$type" | xargs -r kubectl delete "$type" --timeout=60s
done
kubectl annotate storageclass local-path storageclass.kubernetes.io/is-default-class=true --overwrite

# Nodes: added taints and labels, and cordons
kubectl get nodes -o json | jq -r '.items[] | .metadata.name as $n
  | (.spec.taints // [] | .[] | select(.key | contains("node.kubernetes.io") | not) | "taint node \($n) \(.key)-"),
    (.metadata.labels | keys[] | select(contains("/") | not) | "label node \($n) \(.)-"),
    (select(.spec.unschedulable) | "uncordon \($n)")' | while read -r args; do kubectl $args; done

clean_this_machine
run_setup
exit 0
