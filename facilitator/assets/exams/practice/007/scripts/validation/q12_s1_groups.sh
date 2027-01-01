#!/bin/bash
# The groups of the running containers

. "$(dirname "$0")/containers.sh"
groups_are '{"web": ["shop-web-1", "shop-web-2"], "db": ["shop-db-1"], "env_prod": ["shop-web-1", "shop-db-1"], "env_test": ["shop-web-2"]}'
