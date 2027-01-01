#!/bin/bash
# Question 3: Create servers with Terraform, and set them up with Ansible

export TF_CLI_CONFIG_FILE=/home/candidate/.tofurc
rm -rf /tmp/exam/cloud
mkdir -p /tmp/exam/cloud && cd /tmp/exam/cloud || exit 1
practice-machines image
cat > main.tf <<'EOF'
terraform {
  required_providers {
    docker = {
      source = "kreuzwerker/docker"
    }
  }
}

variable "servers" {
  type        = number
  description = "Number of servers"
  default     = 2
}
EOF
printf '%s\n' '[defaults]' 'interpreter_python = auto_silent' 'pipelining = true' > ansible.cfg
