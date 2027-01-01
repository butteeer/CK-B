#!/bin/bash
# The configuration is valid, and still describes the same

. "$(dirname "$0")/project.sh"
init
plan_json -var shop_name=toys -state=none.tfstate
python3 - <<'EOF'
import json, sys
plan = json.load(open("plan.json"))
resources = {r["address"]: r["values"] for r in plan["planned_values"]["root_module"].get("resources", [])}
if set(resources) != {"random_id.token", "local_file.settings"}: sys.exit(f"The resources are {sorted(resources)}")
if "settings_file" not in plan["planned_values"].get("outputs", {}): sys.exit("The output settings_file is missing")
EOF
