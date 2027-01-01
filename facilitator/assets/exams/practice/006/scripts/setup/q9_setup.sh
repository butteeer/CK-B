#!/bin/bash
# Question 9: Let only known devices in

practice-machines start server01
mkdir -p /tmp/exam/pki && cd /tmp/exam/pki || exit 1
{
  openssl req -x509 -newkey rsa:2048 -nodes -days 365 -subj '/CN=Device CA' -keyout ca.key -out ca.crt
  # boris has lost his computer. His certificate is revoked.
  mkdir -p /opt/practice/ca && touch /opt/practice/ca/index.txt && echo 1000 > /opt/practice/ca/crlnumber
  printf '%s\n' '[ca]' 'default_ca=main' '[main]' 'database=/opt/practice/ca/index.txt' 'crlnumber=/opt/practice/ca/crlnumber' 'default_md=sha256' 'default_crl_days=365' > /opt/practice/ca/ca.conf
  openssl req -newkey rsa:2048 -nodes -subj '/CN=boris' -keyout boris.key -out boris.csr
  openssl x509 -req -in boris.csr -CA ca.crt -CAkey ca.key -set_serial 7001 -days 90 -out boris.crt
  openssl ca -config /opt/practice/ca/ca.conf -keyfile ca.key -cert ca.crt -revoke boris.crt
  openssl ca -config /opt/practice/ca/ca.conf -keyfile ca.key -cert ca.crt -gencrl -out revoked.pem
  rm boris.csr
  # For the check: somebody else can also name a certificate "anna"
  openssl req -x509 -newkey rsa:2048 -nodes -days 30 -subj '/CN=anna' -keyout /opt/practice/foreign.key -out /opt/practice/foreign.crt
} > /dev/null 2>&1
chmod 600 ./*.key
docker exec -i server01 bash -s <<'EOF'
mkdir -p /etc/nginx/tls
openssl req -x509 -newkey rsa:2048 -nodes -days 30 -subj '/CN=shop.example' -keyout /etc/nginx/tls/shop.key -out /etc/nginx/tls/shop.crt 2> /dev/null
cat > /etc/nginx/sites-available/default <<'CONF'
server {
    listen 443 ssl;
    server_name shop.example;
    ssl_certificate     /etc/nginx/tls/shop.crt;
    ssl_certificate_key /etc/nginx/tls/shop.key;

    location /       { return 200 "public page\n"; }
    location /admin/ { return 200 "administration\n"; }
}
CONF
nginx
EOF
