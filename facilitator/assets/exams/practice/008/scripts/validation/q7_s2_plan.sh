#!/bin/bash
# Configuration and reality are the same, and the settings are still managed

. "$(dirname "$0")/project.sh"
clean_plan
plan_json
python3 - <<'EOF'
import json, sys
resources = {r["address"]: r for r in json.load(open("plan.json"))["configuration"]["root_module"]["resources"]}
for name in ("web", "cache"):
    e = resources.get(f"docker_container.{name}", {}).get("expressions", {})
    if "cpu_shares" not in e or "restart" not in e: sys.exit(f"The configuration of {name} does not set cpu_shares and restart any more")
EOF
[ $? = 0 ] || exit 1
grep -rq ignore_changes --include='*.tf' . && fail "ignore_changes hides the difference"
exit 0
