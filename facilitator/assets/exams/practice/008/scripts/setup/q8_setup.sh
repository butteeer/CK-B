#!/bin/bash
# Question 8: Separate dev and prod

. "$(dirname "$0")/project.sh"
cat > main.tf <<'EOF'
resource "local_file" "server" {
  count    = 2
  filename = "${path.module}/servers/server-${count.index + 1}.conf"
  content  = "size=medium\n"
}
EOF
