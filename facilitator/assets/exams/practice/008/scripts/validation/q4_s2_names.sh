#!/bin/bash
# The resources are found by name, so that removing one does not touch the others

. "$(dirname "$0")/project.sh"
state_json
clean_plan
plan_json -var 'shops=["lily","violet"]'
python3 - <<'EOF'
import json, sys
changes = [c for c in json.load(open("plan.json")).get("resource_changes", []) if c["change"]["actions"] != ["no-op"]]
if not all(isinstance(c.get("index"), str) for c in changes): sys.exit("The resources are still numbered")
actions = sorted((c["type"], c["index"], "+".join(c["change"]["actions"])) for c in changes)
expected = sorted((t, n, a) for t in ("random_id", "local_file") for n, a in (("tulip", "delete"), ("violet", "create")))
if actions != expected: sys.exit(f"Removing tulip and adding violet would do: {actions}")
EOF
