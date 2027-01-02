#!/bin/bash
# The API server decides what a user may do on the kubelet

. "$(dirname "$0")/../vm.sh"
# The answer of the kubelet to a request from another machine, as an HTTP status
code() { on cp1 <<< "curl -sk -m 10 -o /dev/null -w '%{http_code}' $1 https://worker2:10250/pods"; }
token=$(k create token default -n default) || exit 1
[ "$(code "-H 'Authorization: Bearer $token'")" = 403 ] || exit 1
k get --raw /api/v1/nodes/worker2/proxy/pods | has '.kind == "PodList"'
