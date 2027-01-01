#!/bin/bash
# Question 2: Refuse wrong values

. "$(dirname "$0")/project.sh"
cat > main.tf <<'EOF'
variable "port" {
  type        = number
  description = "Port of the website"
  default     = 8080
}

variable "environment" {
  type        = string
  description = "Where the website runs"
}

resource "local_file" "site" {
  filename = "${path.module}/site.conf"
  content  = "port=${var.port}\nenvironment=${var.environment}\n"
}
EOF
