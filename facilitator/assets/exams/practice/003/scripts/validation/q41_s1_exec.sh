#!/bin/bash
# kubectl exec is refused in production

kubectl exec oven -n bakery-prod -- true 2>&1 | grep -q 'Shells are not allowed in production'
