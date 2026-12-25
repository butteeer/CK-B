#!/bin/bash
# The token is valid for 8 hours

token=$(kubectl config view --raw --kubeconfig=/tmp/exam/robot/report-bot.yaml -o jsonpath='{.users[0].user.token}') || exit 1
[ -n "$token" ] || exit 1
python3 - "$token" <<'EOF'
import base64, json, sys
part = sys.argv[1].split('.')[1]
claims = json.loads(base64.urlsafe_b64decode(part + '=' * (-len(part) % 4)))
sys.exit(claims['exp'] - claims['iat'] != 8 * 3600)
EOF
