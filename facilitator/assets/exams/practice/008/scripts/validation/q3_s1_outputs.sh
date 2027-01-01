#!/bin/bash
# The outputs after the apply

. "$(dirname "$0")/project.sh"
tofu output -json 2> /dev/null | python3 -c '
import json, sys
data = json.load(sys.stdin)
value = lambda name: data.get(name, {}).get("value")
if value("urls") != {"shop": "http://shop.example:8080", "blog": "http://blog.example:8090"}: sys.exit("urls is %s" % value("urls"))
if value("ports") != [8080, 8090, 9000]: sys.exit("ports is %s" % value("ports"))
' || exit 1
clean_plan
