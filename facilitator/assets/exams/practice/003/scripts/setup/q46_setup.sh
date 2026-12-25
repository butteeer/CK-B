#!/bin/bash
# Question 46: Sort out a folder full of certificates

mkdir -p /tmp/exam/found /tmp/exam/answers
work=$(mktemp -d)
cd "$work" || exit 1
for ca in cluster other; do
  openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -keyout $ca.key -out $ca.crt -subj /CN=kubernetes 2> /dev/null
done
make() { # name, CA, subject
  openssl req -new -newkey rsa:2048 -nodes -keyout "$1.key" -out "$1.csr" -subj "$3" 2> /dev/null
  openssl x509 -req -in "$1.csr" -CA "$2.crt" -CAkey "$2.key" -CAcreateserial -days 365 -out "$1.crt" 2> /dev/null
}
make admin cluster /O=system:masters/CN=backup-job
make viewer cluster /O=viewers/CN=admin
make deployer cluster /O=deployers/CN=masters
make foreign other /O=operators/CN=admin
certificates=($(shuf -e cert-a.crt cert-b.crt cert-c.crt cert-d.crt))
keys=($(shuf -e key-1.key key-2.key key-3.key key-4.key))
i=0
for name in admin viewer deployer foreign; do
  cp $name.crt "/tmp/exam/found/${certificates[$i]}"
  cp $name.key "/tmp/exam/found/${keys[$i]}"
  i=$((i + 1))
done
cp cluster.crt /tmp/exam/found/ca.crt
