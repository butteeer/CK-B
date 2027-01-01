#!/bin/bash
# Question 10: Keep the state in Kubernetes

. "$(dirname "$0")/project.sh"
kubectl create namespace tofu-state > /dev/null
cat > main.tf <<'EOF'
resource "random_pet" "shop" {
  length = 3
}

resource "local_file" "shop" {
  filename = "${path.module}/shop.txt"
  content  = "${random_pet.shop.id}\n"
}
EOF
apply
cp -a shop.txt /opt/practice/terraform/
