#!/bin/bash
# The kubelet keeps running and worker1 is ready

. "$(dirname "$0")/../vm.sh"
on worker1 <<< '[ "$(curl -s -m 5 http://127.0.0.1:10248/healthz)" = ok ]' || exit 1
within 90 ready worker1
