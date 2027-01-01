#!/bin/bash
# same_resources PLAN: the new addresses, and nothing is created or deleted

same_resources() {
  python3 - "$original/terraform.tfstate" <<'EOF'
import json, sys
key = next(i["attributes"]["hex"] for r in json.load(open(sys.argv[1]))["resources"] if r["type"] == "random_id" for i in r["instances"])
plan = json.load(open("plan.json"))
changes = {c["address"]: c["change"] for c in plan["resource_changes"]}
if set(changes) != {"random_id.api_key", "module.shop_config.local_file.this"}: sys.exit(f"The resources are {sorted(changes)}")
for address, change in changes.items():
    if change["actions"] != ["no-op"]: sys.exit(f"{address}: {' and '.join(change['actions'])}")
if changes["random_id.api_key"]["before"]["hex"] != key: sys.exit("The key is a new one")
EOF
}
