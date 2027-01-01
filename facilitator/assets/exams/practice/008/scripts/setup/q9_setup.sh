#!/bin/bash
# Question 9: Take over a running container

. "$(dirname "$0")/project.sh"
practice-machines image
docker run -d --init --name shop-db --restart unless-stopped --cpu-shares 512 -e DB_NAME=shop -p 127.0.0.1:5433:5432 \
  practice-server sh -c 'sleep infinity' > /dev/null
docker exec shop-db sh -c 'mkdir -p /data; echo "order 4711" > /data/orders.txt'
docker inspect -f '{{.Id}}' shop-db > /opt/practice/terraform/container
cat > main.tf <<'EOF'
terraform {
  required_providers {
    docker = {
      source = "kreuzwerker/docker"
    }
  }
}
EOF
