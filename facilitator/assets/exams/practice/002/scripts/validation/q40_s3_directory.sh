#!/bin/bash
# etcd uses the new directory

# A stopped etcd can stay in the process list, but without its command line
for pid in $(pgrep -x etcd); do
  tr '\0' ' ' < "/proc/$pid/cmdline" 2> /dev/null; echo
done | grep -qE -- '--data-dir[= ]/tmp/exam/etcd/restored/? '
