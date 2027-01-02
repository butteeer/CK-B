#!/bin/bash
# The file names the changed program

. "$(dirname "$0")/../vm.sh"
[[ "$(on worker1 <<< 'cat /home/candidate/changed.txt' | tr -d '[:space:]')" =~ ^(/usr/bin/)?kubelet$ ]]
