# CK-B VM practice questions: answers

These questions run on real machines: `cp1` is the control plane, `worker1` and `worker2` are the other nodes. Change to a machine with `ssh`, for example `ssh worker1`, and go back with `exit`. Commands with `kubectl` run on `cp1`.

## Question 1: Bring a node back, also after a restart

A node is `NotReady` when its kubelet no longer reports to the API server. So look at the kubelet first:

```bash
ssh worker1
systemctl status kubelet
```

The service is `masked`: systemd refuses to start it, even by hand. Undo that, then start it now and at every start of the machine:

```bash
sudo systemctl unmask kubelet
sudo systemctl enable --now kubelet
exit
```

```bash
kubectl get nodes
```

`start` alone is not enough here. The kubelet would run now, but not after the next restart.

## Question 2: Repair a node that uses swap

The log of the kubelet names the reason:

```bash
ssh worker1
sudo journalctl -u kubelet --no-pager | grep 'command failed' | tail -1
swapon --show
```

Turn the swap off, and remove it from `/etc/fstab`, which turns it on at every start:

```bash
sudo swapoff -a
sudo sed -i '/\sswap\s/d' /etc/fstab
sudo rm /swapfile
sudo systemctl restart kubelet
exit
```

By default, a kubelet does not start on a machine with swap. The setting `failSwapOn: false` would allow it, but this cluster does not want that.

## Question 3: Find out why a running kubelet does not help

The kubelet is healthy, so the problem is its connection to the API server:

```bash
ssh worker2
curl -s http://127.0.0.1:10248/healthz; echo
sudo journalctl -u kubelet --no-pager | grep -o 'dial tcp [^"]*' | tail -1
```

It tries the port `6444`, but the API server uses `6443`. The address is in the kubeconfig file of the kubelet:

```bash
sudo grep server: /etc/kubernetes/kubelet.conf
sudo sed -i 's/:6444/:6443/' /etc/kubernetes/kubelet.conf
sudo systemctl restart kubelet
```

The file also holds the account of the kubelet. Check that it is still the one of this node:

```bash
sudo kubectl --kubeconfig /etc/kubernetes/kubelet.conf auth whoami
exit
```

A copy of `admin.conf` would also make the node ready, but then everybody who gets into this machine would be an administrator of the whole cluster.

## Question 4: Repair a kubelet that stops right after its start

The log of the kubelet contains the reason for every failed start:

```bash
ssh worker1
sudo journalctl -u kubelet --no-pager | grep 'command failed' | tail -1
```

The kubelet does not know the flag `--container-runtime`. It was removed in Kubernetes 1.27. The file with the extra flags is `/var/lib/kubelet/kubeadm-flags.env`:

```bash
echo 'KUBELET_KUBEADM_ARGS=""' | sudo tee /var/lib/kubelet/kubeadm-flags.env
sudo systemctl restart kubelet
sleep 5
sudo journalctl -u kubelet --no-pager | grep 'command failed' | tail -1
```

Only now the second mistake shows up: in `/var/lib/kubelet/config.yaml`, `clusterDNS` has to be a list.

```bash
sudo sed -i 's/^clusterDNS:.*/clusterDNS:\n- 10.96.0.10/' /var/lib/kubelet/config.yaml
sudo systemctl restart kubelet
systemctl is-active kubelet
exit
```

If you only delete `clusterDNS`, the kubelet starts as well. But then new Pods use the DNS server of the machine, which does not know any Services.

## Question 5: Repair a container runtime that refuses the kubelet

`containerd` runs, but the part that talks to the kubelet, the CRI plugin, is missing:

```bash
ssh worker2
sudo crictl info
sudo grep -n disabled_plugins /etc/containerd/config.toml
```

The plugin is on the list of the plugins that are turned off. Empty the list and restart containerd:

```bash
sudo sed -i 's/^disabled_plugins = .*/disabled_plugins = []/' /etc/containerd/config.toml
sudo systemctl restart containerd
sudo crictl info | head -5
exit
```

The kubelet starts by itself a few seconds later. Some packages of containerd come with this plugin turned off, because Docker does not need it.

## Question 6: Let a node start a Pod by itself

A kubelet watches one folder for manifests. Here, it is not the usual `/etc/kubernetes/manifests`:

```bash
ssh worker1
sudo grep staticPodPath /var/lib/kubelet/config.yaml
sudo cat /etc/kubelet.d/beacon.yaml
sudo journalctl -u kubelet --no-pager | grep -i beacon | tail -3
```

The kubelet refuses the manifest. A static Pod must not use ConfigMaps or Secrets, because it also has to start without the API server. Put the values into the manifest:

```bash
sudo tee /etc/kubelet.d/beacon.yaml > /dev/null <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: beacon
  namespace: default
spec:
  containers:
  - name: beacon
    image: busybox:1.36
    command: ["sh", "-c", "while true; do echo \"beacon: $MODE\"; sleep \"$INTERVAL\"; done"]
    env:
    - name: MODE
      value: quiet
    - name: INTERVAL
      value: "30"
EOF
exit
```

The kubelet notices the change by itself. The API server only shows a copy of the Pod, with the name of the node at the end:

```bash
kubectl get pod beacon-worker1
```

## Question 7: Save the state of the cluster

The manifest of etcd names its address and its certificates:

```bash
ssh cp1
sudo grep -E 'listen-client-urls|cert-file|key-file|trusted-ca-file' /etc/kubernetes/manifests/etcd.yaml
```

```bash
sudo etcdctl --endpoints https://127.0.0.1:2379 \
  --cacert /etc/kubernetes/pki/etcd/ca.crt \
  --cert /etc/kubernetes/pki/etcd/server.crt \
  --key /etc/kubernetes/pki/etcd/server.key \
  snapshot save /opt/backup/cluster.db
sudo etcdutl snapshot status /opt/backup/cluster.db -w table
sudo etcdutl snapshot status /opt/backup/cluster.db -w json | jq .revision | sudo tee /opt/backup/revision.txt
exit
```

`etcdctl` talks to a running server, `etcdutl` works with files. Many older guides use `etcdctl snapshot status` and `etcdctl snapshot restore`. Both were removed in etcd 3.6.

## Question 8: Update an old configuration file of kubeadm

kubeadm 1.36 can still read the old version and writes the new one:

```bash
ssh cp1
kubeadm config migrate --old-config kubeadm-old.yaml --new-config kubeadm-new.yaml
sed -i 's/^  certSANs:$/&\n  - k8s.example.com/' kubeadm-new.yaml
kubeadm config validate --config kubeadm-new.yaml
cat kubeadm-new.yaml
exit
```

The biggest difference is `extraArgs`. It used to be a map, and now it is a list of names and values. That way, a flag can be used more than once.

Convert such files before you upgrade kubeadm. Version 1.37 can't read `v1beta3` any more.

## Question 9: Load an AppArmor profile where the Pod runs

AppArmor works per machine, so the profile has to be loaded on the node where the Pod runs. Profiles in `/etc/apparmor.d` are loaded at every start:

```bash
ssh worker1
sudo cp gallery-readonly /etc/apparmor.d/
sudo apparmor_parser -r /etc/apparmor.d/gallery-readonly
sudo grep gallery /sys/kernel/security/apparmor/profiles
exit
```

```bash
ssh cp1
kubectl patch deployment resizer -n gallery -p '{"spec": {"template": {"spec": {"containers": [{"name": "resizer",
  "securityContext": {"appArmorProfile": {"type": "Localhost", "localhostProfile": "gallery-readonly"}}}]}}}}'
kubectl rollout status deployment resizer -n gallery
kubectl exec deployment/resizer -n gallery -- cat /proc/1/attr/current
kubectl exec deployment/resizer -n gallery -- touch /tmp/test
exit
```

The last command has to end with `Permission denied`. `localhostProfile` is the name of the profile, not the path of its file.

## Question 10: Filter system calls on a whole node

```bash
ssh worker1
echo 'seccompDefault: true' | sudo tee -a /var/lib/kubelet/config.yaml
sudo systemctl restart kubelet
systemctl is-active kubelet
exit
```

The setting only affects new containers, so replace the Pods of the Deployment:

```bash
ssh cp1
kubectl rollout restart deployment reports -n legacy
kubectl rollout status deployment reports -n legacy
kubectl exec deployment/reports -n legacy -- grep Seccomp: /proc/1/status
exit
```

`2` means that a filter is active, `0` means that there is none.

## Question 11: Close an open kubelet

See the problem first. Without any credentials, the kubelet lists its Pods:

```bash
ssh worker2
curl -sk https://localhost:10250/pods | head -c 200; echo
```

Change three settings in `/var/lib/kubelet/config.yaml`:

```bash
sudo sed -i -e '/^  anonymous:/{n;s/true/false/}' -e 's/^  mode: AlwaysAllow/  mode: Webhook/' -e 's/^readOnlyPort:.*/readOnlyPort: 0/' /var/lib/kubelet/config.yaml
sudo grep -A2 -E 'anonymous:|^authorization:|^readOnlyPort' /var/lib/kubelet/config.yaml
sudo systemctl restart kubelet
curl -sk https://localhost:10250/pods; echo
exit
```

Now the answer is `Unauthorized`. With the mode `Webhook`, the kubelet asks the API server whether a user may do something. `kubectl logs` and `kubectl exec` still work, because the API server signs in with its own certificate.

## Question 12: Let root in a container be nobody on the node

```bash
ssh cp1
kubectl patch deployment builder -n workshop -p '{"spec": {"template": {"spec": {"hostUsers": false}}}}'
kubectl rollout status deployment builder -n workshop
kubectl exec deployment/builder -n workshop -- id -u
kubectl exec deployment/builder -n workshop -- cat /proc/1/uid_map
exit
```

In `uid_map`, the first number is the user in the container, and the second one is the same user on the node. `0` in the container is now a high number on the node, which owns no files there. Without a user namespace, both are `0`.
