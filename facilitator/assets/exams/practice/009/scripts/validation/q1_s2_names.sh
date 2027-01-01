#!/bin/bash
# The proxy uses the name, and the name server has the right address

. "$(dirname "$0")/company.sh"
gateway=$(docker network inspect bridge -f '{{(index .IPAM.Config 0).Gateway}}')
found=$(dig +short +time=2 +tries=1 app.shop.example "@$gateway")
[ "$found" = "$(address app)" ] || fail "The name server gives the address $found for app.shop.example"
docker exec proxy grep -q shop.example /etc/hosts && fail "The name is in /etc/hosts of the proxy"
docker exec proxy nginx -T 2> /dev/null | grep -v '^[[:space:]]*#' | grep -qE '(proxy_pass[[:space:]]+http://|server[[:space:]]+)app\.shop\.example:8080' || fail "The proxy does not use app.shop.example with the right port"
