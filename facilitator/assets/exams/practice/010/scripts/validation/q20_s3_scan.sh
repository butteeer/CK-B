#!/bin/bash
# The scan reports no problem for the four points

. "$(dirname "$0")/../vm.sh"
[ "$(on cp1 <<< 'kube-bench run --benchmark cis-2.0 --targets master,node --check 1.1.15,1.3.2,1.4.1,4.1.9' | grep -c '^\[PASS\] [0-9]')" = 4 ]
