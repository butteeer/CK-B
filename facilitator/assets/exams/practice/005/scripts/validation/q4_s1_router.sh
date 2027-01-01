#!/bin/bash
# Both machines reach their side of the router

ip netns exec office ping -c 1 -W 2 10.1.0.1 > /dev/null || { echo "office does not reach 10.1.0.1"; exit 1; }
ip netns exec lab ping -c 1 -W 2 10.2.0.1 > /dev/null || { echo "lab does not reach 10.2.0.1"; exit 1; }
