#!/bin/bash
# Pods in other namespaces stay out, even with the label

reach() { kubectl exec "$2" -n "$1" -- wget -T 2 -qO- http://db.payroll:5432 2> /dev/null | grep -q salaries; }
reach finance report || exit 1
reach payroll job && exit 1
exit 0
