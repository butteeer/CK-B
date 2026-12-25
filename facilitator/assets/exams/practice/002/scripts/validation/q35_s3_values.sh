#!/bin/bash
# The other values are the ones that worked

values=$(helm get values webshop -n webshop -o json) || exit 1
jq -e '.replicas == 3 and .image.tag == "1.27-alpine" and .greeting == "Welcome to the shop"' <<< "$values"
