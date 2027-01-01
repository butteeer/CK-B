#!/bin/bash
# run_tests: tofu test without a Docker server

. "$(dirname "$0")/project.sh"
export DOCKER_HOST=unix:///nowhere.sock
cp "$original/main.tf" main.tf
init
run_tests() { timeout 60 tofu test -no-color > .log 2>&1; }
