#!/bin/bash
# containerd still lets systemd manage the cgroups

. "$(dirname "$0")/../vm.sh"
on worker2 <<< 'timeout 20 crictl info > /dev/null 2>&1 && containerd config dump | grep -qE "SystemdCgroup *= *true"'
