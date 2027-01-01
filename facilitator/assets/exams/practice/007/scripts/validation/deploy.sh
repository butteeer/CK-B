#!/bin/bash
# deploy VERSION, start_with VERSION, and the version that is used

. "$(dirname "$0")/project.sh"
deploy() { play deploy.yml -e "version=$1"; }
start_with() { docker exec web1 ln -sfn "/srv/shop/releases/$1" /srv/shop/current; }
used() { docker exec web1 curl -s --max-time 3 http://localhost/; }
trap 'rm -f "$log"; start_with "$original"' EXIT
original=$(basename "$(docker exec web1 readlink /srv/shop/current)")
