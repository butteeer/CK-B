#!/bin/bash
# page PATH [CERTIFICATE KEY]

address=$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' server01)
page() { curl -sk --max-time 5 ${2:+--cert "$2" --key "$3"} "https://$address$1"; }
