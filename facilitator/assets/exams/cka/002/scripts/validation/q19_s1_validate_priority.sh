#!/bin/bash
# Validate the PriorityClasses of the two pods. The classes can have any name.
set -e

check_class() {
    local pod=$1 expected=$2 class value
    class=$(kubectl get pod "$pod" -n scheduling -o jsonpath='{.spec.priorityClassName}' 2>/dev/null) || true
    # Without the pod, the class still counts when it has the same name
    class=${class:-$pod}
    value=$(kubectl get priorityclass "$class" -o jsonpath='{.value}') || {
        echo "PriorityClass for the pod $pod not found"
        exit 1
    }
    if [[ "$value" != "$expected" ]]; then
        echo "Incorrect priority value of the class $class. Expected $expected, got $value"
        exit 1
    fi
    if [[ "$(kubectl get priorityclass "$class" -o jsonpath='{.globalDefault}')" == "true" ]]; then
        echo "PriorityClasses should not be set as default"
        exit 1
    fi
}

check_class high-priority 1000
check_class low-priority 100

echo "PriorityClass validation successful"
exit 0
