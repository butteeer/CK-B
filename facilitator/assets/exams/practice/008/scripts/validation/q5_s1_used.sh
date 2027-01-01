#!/bin/bash
# The project uses the module twice, and the result is the same as before

. "$(dirname "$0")/project.sh"
state_json
clean_plan
plan_json
python3 - <<'EOF'
import json, re, sys
plan = json.load(open("plan.json"))
root = plan["configuration"]["root_module"]
if root.get("resources"): sys.exit("The main folder still has its own resources")
calls = [c for c in root.get("module_calls", {}).values() if c["source"].rstrip("/") == "./modules/site"]
if not calls or len(calls) != len(root["module_calls"]): sys.exit("The module ./modules/site is not used")
for name, port in (("flowers", 8080), ("books", 8090)):
    try: text = open(f"sites/{name}.conf").read()
    except OSError: sys.exit(f"sites/{name}.conf is missing")
    if not re.fullmatch(rf"name={name}\nport={port}\nid=[0-9a-f]{{8}}\n", text): sys.exit(f"sites/{name}.conf is not right")
found = plan["planned_values"].get("outputs", {}).get("urls", {}).get("value")
if sorted(found or []) != ["http://books.example:8090", "http://flowers.example:8080"]: sys.exit(f"The output urls is {found}")
EOF
