#!/bin/bash
# The DNS server answers, for every name of the company

page=$(ip netns exec office curl -s --max-time 5 http://intranet.company.example)
[[ "$page" == intranet* ]] || { echo "The intranet does not open by its name"; exit 1; }
[ "$(ip netns exec office getent ahostsv4 printer.company.example | awk 'NR == 1 {print $1}')" = 10.50.0.90 ] || { echo "Other names are not found"; exit 1; }
