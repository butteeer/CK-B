#!/bin/bash
# The operator has only the rights it needs

can() { kubectl auth can-i "$@" --as=system:serviceaccount:notes-system:notes-operator > /dev/null 2>&1; }
can list notes.office.example -n office && can create configmaps -n office || exit 1
can delete configmaps -n office && exit 1
can update configmaps -n office && exit 1
can delete notes.office.example -n office && exit 1
can get secrets -n office && exit 1
can create pods -n office && exit 1
exit 0
