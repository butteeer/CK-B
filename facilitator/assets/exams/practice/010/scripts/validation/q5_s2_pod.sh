#!/bin/bash
# New Pods start on worker2

. "$(dirname "$0")/../vm.sh"
on worker2 <<< 'timeout 20 crictl info > /dev/null 2>&1' || exit 1
within 90 ready worker2 && test_pod worker2
