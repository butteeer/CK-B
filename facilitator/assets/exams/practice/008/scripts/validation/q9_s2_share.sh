#!/bin/bash
# The new CPU share was set by OpenTofu

"$(dirname "$0")/q9_s1_same.sh" || exit 1
. "$(dirname "$0")/project.sh"
[ "$(docker inspect -f '{{.HostConfig.CpuShares}} {{.HostConfig.RestartPolicy.Name}}' shop-db)" = '1024 unless-stopped' ] || fail "The container does not have the CPU share 1024 and the restart policy unless-stopped"
clean_plan
plan_json
python3 - <<'EOF'
import json, sys
e = json.load(open("plan.json"))["configuration"]["root_module"]["resources"][0]["expressions"]
if not {"cpu_shares", "restart"} <= set(e): sys.exit("The configuration does not set cpu_shares and restart")
EOF
