#!/bin/bash
# An empty OpenTofu project. Copies for the checks are in /opt/practice, which is removed with the session.

export TF_CLI_CONFIG_FILE=/home/candidate/.tofurc TF_IN_AUTOMATION=1 TF_INPUT=0
rm -rf /tmp/exam/terraform
mkdir -p /opt/practice/terraform /tmp/exam/terraform && cd /tmp/exam/terraform || exit 1

apply() { tofu init -no-color > /dev/null && tofu apply -auto-approve -no-color > /dev/null || echo "ERROR: the project could not be applied"; }
