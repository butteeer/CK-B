#!/bin/bash
# Question 4: Replace count with for_each

. "$(dirname "$0")/project.sh"
cat > main.tf <<'EOF'
variable "shops" {
  type    = list(string)
  default = ["rose", "tulip", "lily"]
}

resource "random_id" "token" {
  count       = length(var.shops)
  byte_length = 8
}

resource "local_file" "shop" {
  count    = length(var.shops)
  filename = "${path.module}/shops/${var.shops[count.index]}.conf"
  content  = "token=${random_id.token[count.index].hex}\n"
}
EOF
apply
cp terraform.tfstate /opt/practice/terraform/
