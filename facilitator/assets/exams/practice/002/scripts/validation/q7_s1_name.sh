#!/bin/bash
# The CustomResourceDefinition is found

[ "$(tr -d '[:space:]' < /tmp/exam/crd/name.txt | sed 's#.*/##')" = "managedstores.platform.example" ]
