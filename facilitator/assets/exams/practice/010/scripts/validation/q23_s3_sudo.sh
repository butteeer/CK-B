#!/bin/bash
# The account helper still exists, but cannot become root

. "$(dirname "$0")/../vm.sh"
on worker1 <<< 'id helper > /dev/null 2>&1 && ! sudo -l -U helper | grep -q "may run" && ! sudo -u helper sudo -n true 2> /dev/null'
