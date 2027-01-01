#!/bin/bash
# Which line does the client use, and does the server answer?

# The other end can take a second to notice it
wait_for() { for _ in $(seq 30); do [ "$(ip -n client -j link show dev line1 | jq -r '.[0].operstate')" = "$1" ] && break; sleep 0.1; done; sleep 0.2; }
plug_in() { ip -n router1 link set client up; wait_for UP; }
unplug() { ip -n router1 link set client down; wait_for DOWN; }
trap plug_in EXIT
line() {
  ip netns exec client curl -s --max-time 3 -o /dev/null http://10.200.0.10 || { echo none; return; }
  ip -n client route get 10.200.0.10 | grep -oE 'line[12]'
}
