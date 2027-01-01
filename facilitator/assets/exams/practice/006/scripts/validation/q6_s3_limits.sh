#!/bin/bash
# The certificate of the website is short-lived and cannot sign others

"$(dirname "$0")/q6_s2_website.sh" || exit 1
address=$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' server01)
openssl s_client -connect "$address:443" -servername shop.example < /dev/null 2> /dev/null | openssl x509 > /tmp/shop-check.crt
trap 'rm -f /tmp/shop-check.crt' EXIT
openssl x509 -in /tmp/shop-check.crt -noout -checkend $((91 * 86400)) > /dev/null && { echo "The certificate is valid for more than 90 days"; exit 1; }
openssl x509 -in /tmp/shop-check.crt -noout -text | grep -q 'CA:TRUE' && { echo "The certificate of the website could sign other certificates"; exit 1; }
if docker exec server01 find / -xdev -type f -size -20k -name '*.key' -newer /etc/hostname -exec sha256sum {} + 2> /dev/null | grep -q "^$(sha256sum < /tmp/exam/ca/ca.key | cut -d' ' -f1)"; then echo "The key of the authority is on the web server"; exit 1; fi
exit 0
