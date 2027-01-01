#!/bin/bash
# Without one of the two workspaces, nothing happens

. "$(dirname "$0")/project.sh"
init
tofu workspace new staging > /dev/null 2>&1
for workspace in default staging; do
  TF_WORKSPACE=$workspace tofu plan -no-color > .log 2>&1 && fail "In the workspace $workspace, the plan works"
  tr -d '\n│' < .log | tr -s ' ' | grep -qF 'Select the workspace dev or prod.' || fail "In the workspace $workspace, the message is missing"
done
TF_WORKSPACE=dev tofu plan -no-color > .log 2>&1 || fail "The plan for dev fails"
