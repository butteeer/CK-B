#!/bin/bash
# No program runs with special rights

[ "$(find /opt/practice/tools -type f -perm -755 | wc -l)" = 4 ] || exit 1
[ -z "$(find /opt/practice/tools -perm /6000)" ]
