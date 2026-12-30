#!/bin/bash
# Validate the permissions that the ServiceAccount app-admin gets from Roles. Their names are free.
set -e

ROLES=$(kubectl get rolebinding -n cluster-admin -o json | jq -r '.items[]
    | select(.roleRef.kind == "Role" and any(.subjects[]?;
        .kind == "ServiceAccount" and .name == "app-admin" and .namespace == "cluster-admin"))
    | .roleRef.name')
if [[ -z "$ROLES" ]]; then
    echo "No RoleBinding between a Role and the ServiceAccount app-admin found in namespace cluster-admin"
    exit 1
fi

RULES=$(kubectl get role $ROLES -n cluster-admin -o json | jq -c '[(.items // [.])[].rules[]?]')

check_rule() {
    local resource=$1 verb
    shift
    for verb in "$@"; do
        if ! jq -e --arg resource "$resource" --arg verb "$verb" 'any(.[];
            ((.resources // []) | index($resource) or index("*")) and (.verbs | index($verb) or index("*")))' <<< "$RULES" > /dev/null; then
            echo "Missing permission: $verb $resource"
            exit 1
        fi
    done
}

check_rule pods list get watch
check_rule deployments list get watch update
check_rule configmaps create delete

echo "RBAC validation successful"
exit 0
