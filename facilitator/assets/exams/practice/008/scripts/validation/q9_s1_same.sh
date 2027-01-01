#!/bin/bash
# The container is managed, and it is still the same one

. "$(dirname "$0")/project.sh"
id=$(cat "$original/container")
[ "$(docker inspect -f '{{.Id}} {{.State.Running}}' shop-db 2> /dev/null)" = "$id true" ] || fail "The container shop-db was replaced or stopped"
state_json
python3 - "$id" <<'EOF'
import json, sys
found = {r["address"]: r["values"]["id"] for r in json.load(open("state.json")).get("values", {}).get("root_module", {}).get("resources", [])}
if found != {"docker_container.db": sys.argv[1]}: sys.exit(f"The state has {found or 'no resources'}")
EOF
