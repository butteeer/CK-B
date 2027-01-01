#!/bin/bash
# Question 3: Describe the result with outputs

. "$(dirname "$0")/project.sh"
cat > main.tf <<'EOF'
variable "services" {
  type = map(object({
    port   = number
    public = bool
  }))
}

resource "local_file" "service" {
  for_each = var.services
  filename = "${path.module}/services/${each.key}.conf"
  content  = "port=${each.value.port}\n"
}
EOF
cat > terraform.tfvars <<'EOF'
services = {
  shop    = { port = 8080, public = true }
  blog    = { port = 8090, public = true }
  orders  = { port = 9000, public = false }
  reports = { port = 9000, public = false }
}
EOF
