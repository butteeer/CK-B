#!/bin/bash
# Question 1: Repair a configuration

. "$(dirname "$0")/project.sh"
cat > main.tf <<'EOF'
variable "shop_name" {
  type    = string
  default = "flower"
}

resource "random_id" "token" {
  byte_length = 4
}

resource "local_file" "settings" {
  file_name = "${path.module}/shop.conf"
  content   = "name=${var.shop_name}\ntoken=${random_id.token.hex}\n
}

output "settings_file" {
  description = "Where the settings are"
  value       = local_file.setting.filename
}
EOF
