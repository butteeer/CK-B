#!/bin/bash
# The kubelet refuses requests without credentials

. "$(dirname "$0")/../vm.sh"
# The answer of the kubelet to a request from another machine, as an HTTP status
code() { on cp1 <<< "curl -sk -m 10 -o /dev/null -w '%{http_code}' $1 https://worker2:10250/pods"; }
within 60 ready worker2 && [ "$(code)" = 401 ]
