#!/bin/bash
# Question 12: Build an inventory from running containers

. "$(dirname "$0")/project.sh"
sed -i 's/^inventory = .*/inventory = containers.docker.yml/' ansible.cfg
practice-machines start shop-web-1 --label managed=yes --label role=web --label env=prod
docker run -d --init --name shop-web-2 --label managed=yes --label role=web --label env=test practice-server sleep infinity
docker run -d --init --name shop-db-1 --label managed=yes --label role=db --label env=prod practice-server sleep infinity
docker run -d --init --name old-web --label managed=no --label role=web --label env=prod practice-server sleep infinity
docker run -d --init --name helper practice-server sleep infinity
