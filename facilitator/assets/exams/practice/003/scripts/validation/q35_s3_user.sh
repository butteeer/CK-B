#!/bin/bash
# Fixed base image, and not running as root

grep -qiE '^FROM +(docker.io/(library/)?)?busybox:1\.36( |@|$)' /tmp/exam/build/Dockerfile || exit 1
[ "$(docker run --rm --entrypoint id status-page:2.0 -u 2> /dev/null)" = 10001 ]
