#!/bin/bash
# The other two shops have kept their tokens

. "$(dirname "$0")/project.sh"
[ ! -e shops/rose.conf ] || fail "The shop rose still exists"
state_json
python3 - "$original/terraform.tfstate" <<'EOF'
import json, sys
before = {r["type"]: [i["attributes"] for i in r["instances"]] for r in json.load(open(sys.argv[1]))["resources"]}
names = [a["filename"].split("/")[-1][:-5] for a in before["local_file"]]
tokens = dict(zip(names, (a["content"].strip().split("=")[1] for a in before["local_file"])))
for name in ("tulip", "lily"):
    try: found = open(f"shops/{name}.conf").read().strip()
    except OSError: sys.exit(f"The shop {name} has no file")
    if found != f"token={tokens[name]}": sys.exit(f"The shop {name} has a new token")
state = json.load(open("state.json"))["values"]["root_module"].get("resources", [])
if sorted(r["values"]["hex"] for r in state if r["type"] == "random_id") != sorted(tokens[n] for n in ("tulip", "lily")): sys.exit("The state does not have exactly the two tokens")
EOF
