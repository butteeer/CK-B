#!/bin/bash
# Helpers to look at the servers

address() { docker inspect -f '{{.NetworkSettings.Networks.bridge.IPAddress}}' "$1"; }
fail() { echo "$*"; exit 1; }
page() { curl -s --max-time 4 -H 'Host: www.shop.example' "http://$(address proxy)/"; }
