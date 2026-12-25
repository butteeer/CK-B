#!/bin/bash
# etcd uses the new directory

tr '\0' ' ' < "/proc/$(pgrep -xo etcd)/cmdline" 2> /dev/null | grep -qE -- '--data-dir[= ]/tmp/exam/etcd/restored/? '
