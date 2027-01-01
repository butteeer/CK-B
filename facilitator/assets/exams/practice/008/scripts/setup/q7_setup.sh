#!/bin/bash
# Question 7: Deal with manual changes

. "$(dirname "$0")/project.sh"
practice-machines image
cat > main.tf <<'EOF'
terraform {
  required_providers {
    docker = {
      source = "kreuzwerker/docker"
    }
  }
}

resource "docker_container" "web" {
  name       = "shop-web"
  image      = "practice-server"
  command    = ["sleep", "infinity"]
  init       = true
  cpu_shares = 512
  restart    = "always"
}

resource "docker_container" "cache" {
  name       = "shop-cache"
  image      = "practice-server"
  command    = ["sleep", "infinity"]
  init       = true
  cpu_shares = 512
  restart    = "always"
}
EOF
apply
docker ps -q --no-trunc --filter name=shop- | sort > /opt/practice/terraform/containers
docker update --cpu-shares 1024 shop-web > /dev/null
docker update --restart no shop-cache > /dev/null
