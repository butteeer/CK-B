#!/bin/bash
# Question 9: Load an AppArmor profile where the Pod runs

. "$(dirname "$0")/../vm.sh"
on worker1 <<'EOF' || { echo "ERROR: worker1 does not use AppArmor"; exit 1; }
[ "$(cat /sys/module/apparmor/parameters/enabled)" = Y ] || exit 1
cat > /home/candidate/gallery-readonly <<'PROFILE'
#include <tunables/global>

profile gallery-readonly flags=(attach_disconnected) {
  #include <abstractions/base>

  file,
  signal (receive) peer=runc,
  deny /** w,
}
PROFILE
chown candidate: /home/candidate/gallery-readonly
apparmor_parser -R /home/candidate/gallery-readonly 2> /dev/null
rm -f /etc/apparmor.d/gallery-readonly
EOF
k create namespace gallery
k apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: resizer
  namespace: gallery
spec:
  selector:
    matchLabels:
      app: resizer
  template:
    metadata:
      labels:
        app: resizer
    spec:
      nodeSelector:
        kubernetes.io/hostname: worker1
      terminationGracePeriodSeconds: 1
      containers:
      - name: resizer
        image: busybox:1.36
        command: ["sh", "-c", "while true; do date; sleep 10; done"]
EOF
timeout 90 kubectl rollout status deployment resizer -n gallery --timeout=80s
