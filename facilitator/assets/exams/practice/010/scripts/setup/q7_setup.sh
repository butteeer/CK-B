#!/bin/bash
# Question 7: Save the state of the cluster

. "$(dirname "$0")/../vm.sh"
# The image of etcd contains the tools, but no shell
on cp1 <<'EOF' || { echo "ERROR: the tools of etcd could not be installed"; exit 1; }
cp "/proc/$(pgrep -xo etcd)/root/usr/local/bin/"{etcdctl,etcdutl} /usr/local/bin/ || exit 1
chmod 755 /usr/local/bin/etcdctl /usr/local/bin/etcdutl
rm -rf /opt/backup && mkdir -p /opt/backup
etcdutl version
EOF
