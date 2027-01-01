#!/bin/bash
# Question 4: Connect two networks through a router

. "$(dirname "$0")/network.sh"
machine office router lab
cable office eth0 router office
cable lab eth0 router lab
address office eth0 10.1.0.10/24
address lab eth0 10.2.0.10/24
web lab 80
