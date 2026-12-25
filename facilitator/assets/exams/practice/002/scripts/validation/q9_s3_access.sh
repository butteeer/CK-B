#!/bin/bash
# mira can only read Deployments

can() { kubectl auth can-i "$1" "$2" -n "$3" --as=mira > /dev/null 2>&1; }
can get deployments.apps team-a && can list deployments.apps team-a || exit 1
can delete deployments.apps team-a && exit 1
can create deployments.apps team-a && exit 1
can get pods team-a && exit 1
can get deployments.apps default && exit 1
exit 0
