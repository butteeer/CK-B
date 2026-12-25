#!/bin/bash
# The snapshot of the current state is saved

etcdutl snapshot status /tmp/exam/etcd/backup.db > /dev/null 2>&1 || exit 1
grep -aq '/orders/1002-today' /tmp/exam/etcd/backup.db
