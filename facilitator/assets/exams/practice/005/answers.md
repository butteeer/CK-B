# Networking Practice Questions - Solutions

In many of these questions, the machines are network namespaces. `ip netns exec <machine> <command>` runs a command on one of them. `ip -n <machine> ...` is short for `ip netns exec <machine> ip ...`.

## Question 1: Split a network for four teams

A network with the prefix `/n` has 2^(32-n) addresses. Two of them cannot be used: the first one is the network, the last one is for messages to everybody (broadcast).

| Prefix | Usable addresses | Large enough for |
|---|---|---|
| `/23` | 510 | office (400) |
| `/24` | 254 | lab (200) |
| `/25` | 126 | guests (100) |
| `/26` | 62 | servers (50) |

### Start with the largest network
```bash
mkdir -p /tmp/exam
cat > /tmp/exam/subnets.txt <<'EOF'
office 10.40.8.0/23
lab 10.40.10.0/24
guests 10.40.11.0/25
servers 10.40.11.128/26
EOF
```
If you place the largest network first, every next one starts directly after the one before, and nothing overlaps. `10.40.11.192/26` is left over.

### Check your work
```bash
python3 -c "import ipaddress; [print(n, ipaddress.ip_network(n).num_addresses - 2) for n in ['10.40.8.0/23', '10.40.10.0/24', '10.40.11.0/25', '10.40.11.128/26']]"
```

### Good to know
- A network can only start at a multiple of its size. `10.40.9.0/23` is not a network, because a `/23` starts at an even number in the third place.

## Question 2: Addresses work, names do not

If an address works and its name does not, the network is fine, and only the name resolution is broken.

### Find the cause
```bash
ip netns exec office cat /etc/resolv.conf
ip netns exec office dig +short @10.50.0.53 intranet.company.example
```
The DNS server answers when you ask it directly. But the file has the wrong address: `10.50.0.35` instead of `10.50.0.53`.

### Repair it
```bash
cat > /etc/netns/office/resolv.conf <<'EOF'
nameserver 10.50.0.53
search company.example
EOF
```
`search` is for the short names: the machine adds `company.example` to `intranet` before it asks.

### Check your work
```bash
ip netns exec office getent hosts intranet printer
ip netns exec office curl -s http://intranet
```

### Good to know
- `dig` always asks a DNS server. `getent hosts` uses the same way as other programs, including `/etc/hosts`. If the two differ, look at `/etc/hosts` and `/etc/nsswitch.conf`.

## Question 3: Follow a web request

### Look at the first answer
```bash
curl -sI http://127.0.0.1:8088/old
```
`-I` shows only the headers. The status is `301`, and `Location` names the next address. Without `-L`, curl does not go there.

### Follow all steps
```bash
curl -sIL http://127.0.0.1:8088/old
```
There are three answers: `301`, `302` and `200`. The header `X-Release` is in all of them, but only the last one belongs to the last page.

### Write down the values
```bash
url=http://127.0.0.1:8088/old
{
  curl -s -o /dev/null -w 'status=%{http_code}\n' $url
  curl -sL -o /dev/null -w 'address=%{url_effective}\n' $url
  curl -sIL $url | tr -d '\r' | awk '/^X-Release:/ {value = $2} END {print "release=" value}'
} > /tmp/exam/http.txt
```
You can also type the three lines in an editor.

### Check your work
```bash
cat /tmp/exam/http.txt
```

### Good to know
- `301` means "moved for good", and browsers remember it. `302` is only for now.

## Question 4: Connect two networks through a router

Three things are necessary: the router needs addresses, it must pass on packets, and both machines must know that the way to the other network leads over the router.

### Set up the router
```bash
ip -n router address add 10.1.0.1/24 dev office
ip -n router address add 10.2.0.1/24 dev lab
ip netns exec router sysctl -w net.ipv4.ip_forward=1
```
Linux does not pass on packets for others by default. `ip_forward` turns it into a router.

### Add the routes on both sides
```bash
ip -n office route add 10.2.0.0/24 via 10.1.0.1
ip -n lab route add 10.1.0.0/24 via 10.2.0.1
```
The second route is easily forgotten. Without it, the packets arrive in the lab, but the answers do not find their way back.

### Check your work
```bash
ip netns exec office ping -c 1 10.2.0.10
ip netns exec lab ping -c 1 10.1.0.10
ip netns exec office traceroute -n 10.2.0.10
```

### Good to know
- A default route (`ip route add default via ...`) works too. It is used for everything that has no better route.

## Question 5: Publish an internal website

NAT changes addresses while packets pass through. The gateway needs it in both directions: for visitors, the **destination** changes (DNAT), and for the internal server, the **source** (SNAT or masquerade).

### From outside to the website
```bash
ip netns exec gateway iptables -t nat -A PREROUTING -i outside -p tcp --dport 8080 -j DNAT --to-destination 192.168.50.20:80
```
This happens in `PREROUTING`, before the gateway decides where the packet goes. The source stays as it is, so the website sees the real visitor.

### From inside to the internet
```bash
ip netns exec gateway iptables -t nat -A POSTROUTING -o outside -s 192.168.50.0/24 -j MASQUERADE
```
`-o outside` is important. Without it, the rule would also change the source of the visitors, and the website would only see `192.168.50.1`.

### Check your work
```bash
ip netns exec internet curl -s http://203.0.113.1:8080
ip netns exec web curl -s http://203.0.113.10
```
The answers end with `client=203.0.113.10` and `client=203.0.113.1`.

### Good to know
- The answers need no rules of their own. The kernel remembers every connection and changes the addresses back.
- On a real gateway, `net.ipv4.ip_forward=1` is also necessary. Here it was set already.

## Question 6: Run a small DNS server

### Write the configuration
```bash
cat > /tmp/exam/dnsmasq.conf <<'EOF'
listen-address=10.60.0.53
bind-interfaces
pid-file=/tmp/exam/dnsmasq.pid

# Do not use the settings of this computer
no-resolv
no-hosts

# Own zone: never ask anybody else about it
local=/lab.example/
host-record=web.lab.example,10.60.0.80
host-record=mail.lab.example,10.60.0.25
cname=www.lab.example,web.lab.example
mx-host=lab.example,mail.lab.example,10

# Everything else
server=10.60.0.1
EOF
```
- `host-record` creates both directions: the address of the name, and the name of the address
- `local=/lab.example/` makes unknown names in the zone end with `NXDOMAIN`. Without this line, dnsmasq would ask the provider

### Start the server
```bash
ip netns exec dns dnsmasq --test --conf-file=/tmp/exam/dnsmasq.conf
ip netns exec dns dnsmasq --conf-file=/tmp/exam/dnsmasq.conf
```
The first command only checks the file. The second one starts the server, which goes to the background by itself.

### Check your work
```bash
for name in web.lab.example www.lab.example www.outside.example; do ip netns exec client dig +short @10.60.0.53 $name; done
ip netns exec client dig +short @10.60.0.53 lab.example MX
ip netns exec client dig +short @10.60.0.53 -x 10.60.0.80
ip netns exec client dig @10.60.0.53 nothing.lab.example | grep status
```

### Good to know
- After a change, stop the server with `kill $(cat /tmp/exam/dnsmasq.pid)` and start it again.

## Question 7: Share requests between two servers

### Write the configuration
On the server `lb`:
```bash
ssh lb 'sudo tee /etc/nginx/sites-available/default > /dev/null' <<'EOF'
upstream website {
    server web1 weight=3;
    server web2;
}

server {
    listen 80 default_server;

    location / {
        proxy_pass http://website;
        proxy_set_header X-Real-IP $remote_addr;
    }
}
EOF
```
- `upstream` is the group of servers. Without `weight`, a server has the weight 1, so the shares are 3 to 1
- For `web1` and `web2`, every request comes from `lb`. The header tells them who the client really is

### Test it and load it
```bash
ssh lb 'sudo nginx -t && sudo nginx -s reload'
```

### Check your work
```bash
sleep 1
curl -s 'http://10.71.0.10/?[1-40]' | sort | uniq -c
```
You see about 30 answers from `web1` and 10 from `web2`.

### Good to know
- If a server cannot be reached, nginx tries the next one and then leaves the broken one out for 10 seconds. You can change this with `max_fails` and `fail_timeout`.

## Question 8: Reach a server behind a jump host

### Name the jump host in the settings
```bash
cat >> ~/.ssh/config <<'EOF'
Host db01
  HostName 10.73.0.20
  User admin
  ProxyJump bastion
EOF
```
With `ProxyJump`, SSH connects to `bastion` and from there opens a line to `db01`. The login to `db01` still happens on this terminal, so the private key never leaves it. For a single time, `ssh -J bastion admin@10.73.0.20` does the same.

### Open the tunnel
```bash
ssh -f -N -L 127.0.0.1:15432:127.0.0.1:5432 db01
```
- `-L` connects a port here with an address **as seen from db01**. There, `127.0.0.1` is the server itself
- `-N` runs no command, and `-f` goes to the background after the login

### Check your work
```bash
ssh db01 hostname
nc -w 3 127.0.0.1 15432 < /dev/null
```

### Good to know
- Agent forwarding (`ssh -A`) also works without copying the key, but then the administrator of the jump host can use your key while you are logged in. `ProxyJump` does not have this problem.

## Question 9: Build a container network by hand

### The bridge
```bash
ip -n host01 link add br0 type bridge
ip -n host01 address add 10.80.0.1/24 dev br0
ip -n host01 link set br0 up
```
A bridge is a virtual switch. With an address, the host itself is connected to it too.

### A cable for each box
```bash
for number in 1 2; do
  ip -n host01 link add veth$number type veth peer name eth0 netns box$number
  ip -n host01 link set veth$number master br0 up
  ip -n box$number address add 10.80.0.1$number/24 dev eth0
  ip -n box$number link set eth0 up
  ip -n box$number route add default via 10.80.0.1
done
```
A veth pair is a cable with two ends. One end stays on the host and is connected to the bridge, the other one is in the box and is called `eth0`.

### The way to the internet
```bash
ip netns exec host01 sysctl -w net.ipv4.ip_forward=1
ip netns exec host01 iptables -t nat -A POSTROUTING -s 10.80.0.0/24 ! -o br0 -j MASQUERADE
```
`! -o br0` leaves the traffic between the boxes as it is. Docker creates the same rule.

### Check your work
```bash
ip netns exec box1 ping -c 1 10.80.0.12
ip netns exec box2 curl -s http://203.0.113.10
```

### Good to know
- To see the same on a computer with Docker: `ip link show master docker0` and `iptables -t nat -S POSTROUTING`.

## Question 10: Small requests work, large ones hang

When something works with little data and hangs with much data, think of the packet size (MTU).

### Find the cause
```bash
ip netns exec client ping -c 1 -W 1 -M do -s 1472 10.1.0.10
ip netns exec client ping -c 1 -W 1 -M do -s 1372 10.1.0.10
ip -n router1 link show tunnel | head -1
```
`-M do` forbids splitting the packets. 1372 bytes plus 28 bytes of headers are 1400 and fit through the tunnel, 1472 bytes do not. This is normal: a router then sends the message "too large, the limit is 1400" to the sender, and the sender continues with smaller packets. Here, `server` never gets this message. Look at the firewall of the router in front of the tunnel:
```bash
ip netns exec router1 iptables -S
```
`-A OUTPUT -p icmp -m icmp --icmp-type 3 -j DROP`: the router throws away its own messages of the type "destination unreachable". "Too large" is one of them.

### Repair it
```bash
ip netns exec router1 iptables -D OUTPUT -p icmp --icmp-type destination-unreachable -j DROP
```

### Check your work
```bash
ip netns exec client curl -s -m 5 -o /dev/null -w '%{size_download}\n' http://10.1.0.10/large
```
It prints `1000000`.

### Good to know
- If the message is lost somewhere you have no access to, a router can correct the size that both sides agree on at the start of a connection: `iptables -t mangle -A FORWARD -p tcp --tcp-flags SYN,RST SYN -j TCPMSS --clamp-mss-to-pmtu`. This would be right here too.
- Never block all ICMP. It is not only ping.

## Question 11: Protect a server with a firewall

With `nft`, one table of the type `inet` applies to IPv4 and IPv6. With `iptables`, you would have to write every rule twice.

### Write the rules
```bash
cat > /tmp/exam/firewall.nft <<'EOF'
table inet firewall {
  chain input {
    type filter hook input priority filter; policy drop;

    ct state established,related accept
    iif lo accept

    meta l4proto { icmp, ipv6-icmp } accept

    tcp dport 80 accept
    ip saddr 10.90.1.0/24 tcp dport 22 accept
    ip6 saddr fd00:90:1::/64 tcp dport 22 accept
  }
}
EOF
```
- `policy drop` blocks everything that no rule allows, also ports that are opened later
- `ct state established` lets the answers in when the server itself opens a connection
- `ipv6-icmp` is more than ping. IPv6 uses it to find its neighbours. Without it, IPv6 stops working after a short time

### Load them
```bash
ip netns exec server nft -f /tmp/exam/firewall.nft
```

### Check your work
```bash
ip netns exec visitor curl -s -m 2 http://10.90.0.10
ip netns exec visitor curl -s -m 2 'http://[fd00:90::10]:5432' || echo blocked
ip netns exec admin curl -s -m 2 'http://[fd00:90:1::10]:22'
ip netns exec server curl -s -m 2 http://10.90.1.20:8000
```

### Good to know
- On a server that you reach over SSH, a mistake locks you out. Load new rules together with a way back, for example `sleep 60 && nft flush ruleset &`, and stop it when everything works.

## Question 12: Use a second line when the first one fails

### Add the second route
```bash
ip -n client route add 10.200.0.0/24 via 10.102.0.1 metric 100
```
If there are two routes to the same network, the one with the lower metric is used. The first route has no metric, which means 0.

### Pull out the cable
```bash
ip -n router1 link set client down
ip -n client route show 10.200.0.0/24
```
The first route is still there, with the note `linkdown`, and Linux still uses it. By default, a lost cable does not change the routes. This setting tells Linux to leave out such routes:
```bash
ip netns exec client sysctl -w net.ipv4.conf.all.ignore_routes_with_linkdown=1
ip -n client route get 10.200.0.10
```
Now the answer is `dev line2`.

### Plug it in again
```bash
ip -n router1 link set client up
sleep 1
ip -n client route get 10.200.0.10
```
The client uses `line1` again.

### Good to know
- This only helps when the cable itself is dead. If the cable works but the router behind it does not pass on packets, you need a program that tests the connection, or a routing protocol like OSPF or BGP.
