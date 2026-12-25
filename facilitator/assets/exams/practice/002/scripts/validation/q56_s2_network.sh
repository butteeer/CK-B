#!/bin/bash
# The network plugin is correct

[ "$(tr -d '[:space:]"' < /tmp/exam/parts/network.txt)" = flannel ]
