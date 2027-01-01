#!/bin/bash
# Question 4: Write a settings file from a template

. "$(dirname "$0")/project.sh"
cat > hosts <<'EOF'
[web]
web1 http_port=8080
web2 http_port=9090 workers=6

[db]
db1 db_address=10.0.5.11
db2 db_address=10.0.5.12

[all:vars]
env=prod
EOF
servers web1 web2
