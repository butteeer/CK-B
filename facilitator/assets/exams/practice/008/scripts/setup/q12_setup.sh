#!/bin/bash
# Question 12: Encrypt the state

. "$(dirname "$0")/project.sh"
mkdir -p /tmp/exam/shop
cat > main.tf <<'EOF'
resource "random_password" "database" {
  length  = 24
  special = false
}

resource "local_sensitive_file" "database" {
  filename = "/tmp/exam/shop/database.conf"
  content  = "password=${random_password.database.result}\n"
}
EOF
apply
echo 'output "file" { value = local_sensitive_file.database.filename }' > outputs.tf
tofu plan -no-color -out=release.tfplan > /dev/null
tofu apply -no-color release.tfplan > /dev/null
cp /tmp/exam/shop/database.conf /opt/practice/terraform/
echo 'practice-passphrase-for-the-state' > /tmp/exam/passphrase
chmod 600 /tmp/exam/passphrase
