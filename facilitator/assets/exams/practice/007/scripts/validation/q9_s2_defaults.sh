#!/bin/bash
# Port and environment have defaults, and can be changed

. "$(dirname "$0")/role.sh"
trap 'rm -f "$log" "$test_play"; timeout 60 ansible-playbook site.yml > /dev/null 2>&1' EXIT
use_role 'website_name: Book shop'
[ $status = 0 ] && [ "$(answer 8080)" = 'Book shop (prod)' ] || { echo "The role does not work with only a name"; exit 1; }
use_role 'website_name: Toy shop' 'website_port: 8090' 'website_env: dev'
[ $status = 0 ] && [ "$(answer 8090)" = 'Toy shop (dev)' ] || { echo "The role does not use the port and the environment it gets"; exit 1; }
