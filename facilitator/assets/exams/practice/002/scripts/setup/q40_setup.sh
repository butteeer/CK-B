#!/bin/bash
# Question 40: Back up etcd and restore a snapshot

if ! command -v etcdutl > /dev/null; then
  case $(uname -m) in aarch64|arm64) arch=arm64;; *) arch=amd64;; esac
  work=$(mktemp -d)
  curl -sL "https://github.com/etcd-io/etcd/releases/download/v3.6.5/etcd-v3.6.5-linux-$arch.tar.gz" | tar -xz -C "$work" --strip-components=1
  cp "$work"/etcd "$work"/etcdctl "$work"/etcdutl /usr/local/bin/ && rm -r "$work"
fi
mkdir -p /tmp/exam/etcd/pki && cd /tmp/exam/etcd/pki
openssl req -x509 -newkey rsa:2048 -nodes -days 365 -keyout ca.key -out ca.crt -subj /CN=etcd-ca 2> /dev/null
for name in server client; do
  openssl req -new -newkey rsa:2048 -nodes -keyout $name.key -out $name.csr -subj /CN=$name -addext subjectAltName=DNS:localhost,IP:127.0.0.1 2> /dev/null
  openssl x509 -req -in $name.csr -CA ca.crt -CAkey ca.key -days 365 -copy_extensions copy -out $name.crt 2> /dev/null
done
rm *.csr ca.key
cat > /tmp/exam/etcd/start-etcd.sh <<'EOF'
#!/bin/bash
# Stops etcd and starts it again with the data in this directory
DATA_DIR=/tmp/exam/etcd/data

PKI=/tmp/exam/etcd/pki
pkill -x etcd && sleep 1
setsid nohup etcd --data-dir "$DATA_DIR" \
  --listen-client-urls https://127.0.0.1:2379 --advertise-client-urls https://127.0.0.1:2379 \
  --cert-file $PKI/server.crt --key-file $PKI/server.key \
  --trusted-ca-file $PKI/ca.crt --client-cert-auth \
  > /tmp/exam/etcd/etcd.log 2>&1 < /dev/null &
for _ in $(seq 20); do
  etcdctl --endpoints https://127.0.0.1:2379 --cacert $PKI/ca.crt --cert $PKI/client.crt --key $PKI/client.key endpoint health > /dev/null 2>&1 && echo "etcd is running" && exit 0
  sleep 0.5
done
echo "etcd did not start, see /tmp/exam/etcd/etcd.log"
exit 1
EOF
chmod +x /tmp/exam/etcd/start-etcd.sh
/tmp/exam/etcd/start-etcd.sh
export ETCDCTL_ENDPOINTS=https://127.0.0.1:2379 ETCDCTL_CACERT=$PWD/ca.crt ETCDCTL_CERT=$PWD/client.crt ETCDCTL_KEY=$PWD/client.key
etcdctl put /settings/currency EUR; etcdctl put /settings/language en; etcdctl put /orders/1001 paid
etcdctl snapshot save /tmp/exam/etcd/yesterday.db
etcdctl del /settings/currency; etcdctl put /orders/1002-today open
