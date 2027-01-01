#!/bin/bash
# The outputs follow the variable

. "$(dirname "$0")/project.sh"
init
cat > other.json <<'EOF'
{"services": {"wiki": {"port": 10080, "public": true}, "mail": {"port": 993, "public": false}, "chat": {"port": 8443, "public": true}, "stats": {"port": 8443, "public": false}}}
EOF
mv other.json other.tfvars.json
plan_json -var-file=other.tfvars.json
python3 - <<'EOF'
import json, sys
outputs = json.load(open("plan.json"))["planned_values"].get("outputs", {})
value = lambda name: outputs.get(name, {}).get("value")
if value("urls") != {"wiki": "http://wiki.example:10080", "chat": "http://chat.example:8443"}: sys.exit(f"With other services, urls is {value('urls')}")
if value("ports") != [993, 8443, 10080]: sys.exit(f"With other services, ports is {value('ports')}")
EOF
