#!/bin/bash
# Question 1: Repair a website with several faults

mkdir -p /tmp/exam/dns /opt/practice
gateway=$(docker network inspect bridge -f '{{(index .IPAM.Config 0).Gateway}}')
address() { docker inspect -f '{{.NetworkSettings.Networks.bridge.IPAddress}}' "$1"; }

practice-machines start old-app
practice-machines start app --cap-add NET_ADMIN
practice-machines start proxy --dns "$gateway" --dns-search .

# The name server of the company, on this terminal
echo "$(address old-app) app.shop.example" > /tmp/exam/dns/hosts
echo "$(address proxy) www.shop.example" >> /tmp/exam/dns/hosts
dnsmasq --conf-file=/dev/null --no-resolv --no-hosts --bind-interfaces --listen-address="$gateway" --addn-hosts=/tmp/exam/dns/hosts --pid-file=/opt/practice/dns.pid --user=root

docker exec -i app bash -s <<EOF
echo 'server { listen 8080; default_type text/plain; location / { return 200 "Welcome to the shop\n"; } }' > /etc/nginx/sites-available/default
nginx
iptables -A INPUT -i lo -j ACCEPT
iptables -A INPUT -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
iptables -A INPUT -p tcp --dport 22 -j ACCEPT
iptables -A INPUT -p tcp -s $(address old-app) --dport 8080 -m comment --comment "only the proxy" -j ACCEPT
iptables -P INPUT DROP
EOF

docker exec -i proxy bash -s <<'EOF'
cat > /etc/nginx/sites-available/default <<'CONF'
server {
    listen 80;
    server_name www.shop.example;

    location / {
        proxy_pass http://app.shop.example:8000;
        proxy_connect_timeout 2s;
    }
}
CONF
nginx
EOF
