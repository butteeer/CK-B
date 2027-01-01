#!/bin/bash
# An additional group, not the main one

docker exec server01 id -nG deploy | grep -qw release || { echo "deploy is not in the group release"; exit 1; }
[ "$(docker exec server01 id -ng deploy)" = deploy ] || { echo "The main group is not deploy"; exit 1; }
