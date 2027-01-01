#!/bin/bash
# If a server does not come back, the others are not touched

. "$(dirname "$0")/project.sh"
trap 'rm -f "$log"; docker exec web2 bash -c "rm -f /etc/shop-broken; shop-update 1.0" > /dev/null; sleep 1.2' EXIT
for server in web1 web2 web3; do docker exec "$server" bash -c ': > /var/log/shop-update.log; rm -f /etc/shop-broken'; done
docker exec web2 touch /etc/shop-broken
play update.yml -e "version=6.$RANDOM"
[ $status != 0 ] || { echo "The run looks successful, although web2 did not come back"; exit 1; }
[ "$(docker exec web1 grep -c ready /var/log/shop-update.log)" = 1 ] || { echo "web1 should have been updated before web2"; exit 1; }
[ "$(docker exec web2 grep -c stop /var/log/shop-update.log)" = 1 ] || { echo "web2 was not updated"; exit 1; }
[ "$(docker exec web3 grep -c stop /var/log/shop-update.log)" = 0 ] || { echo "web3 was updated, although web2 is broken"; exit 1; }
