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

# A rule only works with the right API group: "" for the core group, "apps" for Deployments
check_rule() {
    local group=$1 resource=$2 verb
    shift 2
    for verb in "$@"; do
        if ! jq -e --arg group "$group" --arg resource "$resource" --arg verb "$verb" 'any(.[];
            ((.apiGroups // []) | index($group) or index("*"))
            and ((.resources // []) | index($resource) or index("*"))
            and (.verbs | index($verb) or index("*")))' <<< "$RULES" > /dev/null; then
            echo "Missing permission: $verb $resource in the API group \"$group\""
            exit 1
        fi
    done
}

check_rule "" pods list get watch
check_rule apps deployments list get watch update
check_rule "" configmaps create delete

echo "RBAC validation successful"
exit 0
