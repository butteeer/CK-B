#!/bin/bash
# The Pod without its volume is found

grep -qxE '(pod/)?packer-6d9f[[:space:]]*' /tmp/exam/events/volume.txt
