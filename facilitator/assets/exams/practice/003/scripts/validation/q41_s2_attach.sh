#!/bin/bash
# kubectl attach is refused in production

timeout 5 kubectl attach oven -n bakery-prod 2>&1 | grep -q 'Shells are not allowed in production'
