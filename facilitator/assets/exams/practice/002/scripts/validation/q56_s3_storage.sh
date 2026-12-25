#!/bin/bash
# The provisioner is correct

[ "$(tr -d '[:space:]' < /tmp/exam/parts/storage.txt)" = "rancher.io/local-path" ]
