#!/bin/bash
# Small building blocks for simulated networks. Every machine is a network
# namespace: it has its own interfaces, addresses, routes, firewall and ports.

mkdir -p /tmp/exam /opt/practice
cp "$(dirname "${BASH_SOURCE[0]}")/web.py" /opt/practice/

on() { ip netns exec "$@"; }

# machine NAME...: machines without a network. The settings do not depend on those of this computer.
machine() {
  local name
  for name in "$@"; do
    ip netns add "$name"
    ip -n "$name" link set lo up
    on "$name" sysctl -qw net.ipv4.ip_forward=0 net.ipv4.conf.all.rp_filter=0 net.ipv4.conf.default.rp_filter=0 \
      net.ipv4.conf.all.ignore_routes_with_linkdown=0 net.ipv4.conf.default.ignore_routes_with_linkdown=0 \
      net.ipv4.tcp_mtu_probing=0 net.ipv6.conf.default.accept_dad=0
  done
}

# cable MACHINE INTERFACE MACHINE INTERFACE
cable() {
  ip -n "$1" link add "$2" type veth peer name "$4" netns "$3"
  ip -n "$1" link set "$2" up
  ip -n "$3" link set "$4" up
}

# address MACHINE INTERFACE ADDRESS...
address() {
  local machine=$1 interface=$2 value
  shift 2
  for value in "$@"; do ip -n "$machine" address add "$value" dev "$interface"; done
}

# plug MACHINE ADDRESS: connect eth0 of a machine to the common switch
plug() {
  if ! ip netns list | grep -qw switch; then
    machine switch
    ip -n switch link add br0 type bridge
    ip -n switch link set br0 up
  fi
  cable "$1" eth0 switch "$1"
  ip -n switch link set "$1" master br0
  address "$1" eth0 "$2"
}

background() { setsid nohup "$@" > /dev/null 2>&1 < /dev/null & }

# web MACHINE PORT...: web servers that answer with their name and the address of the client
web() {
  local machine=$1 port
  shift
  for port in "$@"; do
    background ip netns exec "$machine" python3 /opt/practice/web.py "$machine" "$port"
    for _ in $(seq 50); do on "$machine" ss -ltn | grep -q ":$port " && break; sleep 0.1; done
  done
}
