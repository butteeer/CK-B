#!/bin/bash
# Question 5: Write a module

. "$(dirname "$0")/project.sh"
cat > main.tf <<'EOF'
resource "random_id" "flowers" {
  byte_length = 4
}

resource "local_file" "flowers" {
  filename = "${path.root}/sites/flowers.conf"
  content  = <<-EOT
    name=flowers
    port=8080
    id=${random_id.flowers.hex}
  EOT
}

resource "random_id" "books" {
  byte_length = 4
}

resource "local_file" "books" {
  filename = "${path.root}/sites/books.conf"
  content  = <<-EOT
    name=books
    port=8090
    id=${random_id.books.hex}
  EOT
}

output "urls" {
  value = ["http://flowers.example:8080", "http://books.example:8090"]
}
EOF
