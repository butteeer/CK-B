#!/bin/bash
# Question 11: Write tests

. "$(dirname "$0")/project.sh"
cat > main.tf <<'EOF'
terraform {
  required_providers {
    docker = {
      source = "kreuzwerker/docker"
    }
  }
}

variable "environment" {
  type = string

  validation {
    condition     = contains(["dev", "prod"], var.environment)
    error_message = "The environment must be dev or prod."
  }
}

resource "docker_container" "web" {
  name    = "web-${var.environment}"
  image   = "practice-server"
  memory  = var.environment == "prod" ? 512 : 128
  restart = var.environment == "prod" ? "always" : "no"
}
EOF
tofu init -no-color > /dev/null
cp main.tf /opt/practice/terraform/
