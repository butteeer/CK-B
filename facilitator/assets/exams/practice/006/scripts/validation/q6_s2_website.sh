#!/bin/bash
# The website shows a certificate for both names, signed by the authority

address=$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' server01)
for name in shop.example www.shop.example; do
  curl -s --max-time 5 --cacert /tmp/exam/ca/ca.crt --resolve "$name:443:$address" "https://$name/" | grep -q 'Welcome to the shop' || { echo "https://$name is not trusted"; exit 1; }
done
