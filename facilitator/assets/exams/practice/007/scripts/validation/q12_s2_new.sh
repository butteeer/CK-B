#!/bin/bash
# New containers appear by themselves

. "$(dirname "$0")/containers.sh"
trap 'docker rm -f shop-cache-1 other-1 > /dev/null 2>&1' EXIT
docker run -d --init --name shop-cache-1 --label managed=yes --label role=cache --label env=stage practice-server sleep infinity > /dev/null
docker run -d --init --name other-1 --label role=cache practice-server sleep infinity > /dev/null
groups_are '{"web": ["shop-web-1", "shop-web-2"], "db": ["shop-db-1"], "cache": ["shop-cache-1"], "env_prod": ["shop-web-1", "shop-db-1"], "env_test": ["shop-web-2"], "env_stage": ["shop-cache-1"]}'
