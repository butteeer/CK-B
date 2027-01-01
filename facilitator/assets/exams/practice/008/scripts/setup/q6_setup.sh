#!/bin/bash
# Question 6: Rename resources without replacing them

. "$(dirname "$0")/project.sh"
mkdir -p modules/config-file
cat > modules/config-file/main.tf <<'EOF'
variable "path" {
  type = string
}

variable "content" {
  type = string
}

resource "local_file" "this" {
  filename        = var.path
  content         = var.content
  file_permission = "0640"
}
EOF
cat > main.tf <<'EOF'
resource "random_id" "x" {
  byte_length = 16
}

resource "local_file" "file1" {
  filename        = "${path.root}/shop.conf"
  content         = "api_key=${random_id.x.hex}\n"
  file_permission = "0640"
}
EOF
apply
cp -a terraform.tfstate shop.conf /opt/practice/terraform/
