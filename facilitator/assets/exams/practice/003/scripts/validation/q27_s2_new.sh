#!/bin/bash
# The new token belongs to deployer and is valid for one hour

token=$(tr -d '[:space:]' < /tmp/exam/tokens/deployer.txt); [ -n "$token" ] || exit 1
review=$(kubectl create -o json -f - <<EOF
{"apiVersion": "authentication.k8s.io/v1", "kind": "TokenReview", "spec": {"token": "$token"}}
EOF
) || exit 1
jq -e '.status.authenticated == true and .status.user.username == "system:serviceaccount:deploy-bot:deployer"' <<< "$review" || exit 1
python3 - "$token" <<'EOF'
import base64, json, sys
part = sys.argv[1].split(".")[1]
claims = json.loads(base64.urlsafe_b64decode(part + "=" * (-len(part) % 4)))
sys.exit(not 3500 <= claims["exp"] - claims["iat"] <= 3700)
EOF
