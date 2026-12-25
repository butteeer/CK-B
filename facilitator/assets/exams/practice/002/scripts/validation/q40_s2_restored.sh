#!/bin/bash
# etcd has the lost key again

cd /tmp/exam/etcd/pki || exit 1
[ "$(etcdctl --endpoints https://127.0.0.1:2379 --cacert ca.crt --cert client.crt --key client.key get /settings/currency --print-value-only 2> /dev/null)" = EUR ]
