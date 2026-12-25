#!/bin/bash
# Question 34: Renew the certificate that expires first

mkdir -p /tmp/exam/pki && cd /tmp/exam/pki
openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -keyout ca.key -out ca.crt -subj /CN=practice-ca 2> /dev/null
names=(apiserver etcd-server metrics-server registry)
soon=${names[1 + RANDOM % 3]}
for name in "${names[@]}"; do
  days=$((200 + RANDOM % 100)); [ "$name" = "$soon" ] && days=12
  openssl req -new -newkey rsa:2048 -nodes -keyout $name.key -out $name.csr -subj "/O=practice/CN=$name" -addext "subjectAltName=DNS:$name.internal.example,DNS:$name,IP:10.10.0.$((RANDOM % 200 + 10))" 2> /dev/null
  openssl x509 -req -in $name.csr -CA ca.crt -CAkey ca.key -days $days -copy_extensions copy -out $name.crt 2> /dev/null
  rm $name.csr
done
echo "$soon" > /tmp/exam/.expiring
openssl x509 -in $soon.crt -noout -subject -ext subjectAltName > /tmp/exam/.expiring-names
openssl x509 -in $soon.crt -noout -pubkey > /tmp/exam/.expiring-key
