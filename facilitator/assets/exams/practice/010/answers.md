# CK-B VM practice questions: answers

These questions run on real machines: `cp1` is the control plane, `worker1` and `worker2` are the other nodes. Change to a machine with `ssh`, for example `ssh worker1`, and go back with `exit`. Commands with `kubectl` run on `cp1` or on the terminal. Commands for more than one machine run on the terminal.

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

## Question 13: Find out why Pods on one node never start

The events of a Pod name the reason:

```bash
kubectl get pods -n parcels -o wide
kubectl get events -n parcels | grep FailedCreatePodSandBox | tail -1
```

containerd looks for a network plugin called `legacy-bridge`, which does not exist. It reads the configuration of the network from `/etc/cni/net.d`, and uses only the first file in alphabetical order:

```bash
ssh worker2
sudo ls /etc/cni/net.d
sudo rm /etc/cni/net.d/00-legacy.conflist
exit
```

The file of Calico, the network of this cluster, is the first one again. The kubelet tries again by itself, so the Pods start within a minute. To avoid the wait, replace them:

```bash
kubectl delete pods --all -n parcels
kubectl rollout status deployment courier -n parcels
```

A node with a broken plugin still is `Ready`, because containerd only checks whether there is a configuration at all.

## Question 14: Give a node its identity back

```bash
ssh worker1
sudo journalctl -u kubelet --no-pager | grep 'command failed' | tail -1
sudo grep client-certificate /etc/kubernetes/kubelet.conf
sudo ls -l /var/lib/kubelet/pki
exit
```

The message mentions `bootstrap-kubelet.conf`, but this file is normally not there. The kubelet only looks for it because its own certificate is missing: `kubelet.conf` points to `/var/lib/kubelet/pki/kubelet-client-current.pem`, which was deleted.

`kubeadm` can issue a new one on the control plane. Run these commands on the terminal, so that the file gets from one machine to the other:

```bash
ssh -n cp1 sudo kubeadm kubeconfig user --org system:nodes --client-name system:node:worker1 > worker1.conf
ssh worker1 'sudo tee /etc/kubernetes/kubelet.conf > /dev/null' < worker1.conf
rm worker1.conf
ssh -n worker1 sudo systemctl restart kubelet
```

The name and the group are important. They give a kubelet exactly the rights that it needs for its own node. Check it:

```bash
ssh -n worker1 sudo kubectl --kubeconfig /etc/kubernetes/kubelet.conf auth whoami
kubectl get nodes
```

Another way is to remove the node with `kubeadm reset` and to let it join again.

## Question 15: Take a machine from an old cluster into this one

`kubeadm join` refuses a machine that still has files of another cluster. `kubeadm reset` removes them, except for the configuration of the network:

```bash
ssh worker2
sudo kubeadm reset -f
sudo ls /etc/cni/net.d
sudo rm /etc/cni/net.d/05-depot.conflist
exit
```

If the old file stayed there, the node would become `Ready`, but its Pods would get addresses that no other node can reach. Delete the file and not the folder: containerd watches the folder, and restarts when it disappears.

Create a token with a short life on the control plane. The output is the whole command for the other machine. On the terminal, you can save it and use it directly:

```bash
ssh -n cp1 sudo kubeadm token create --ttl 1h --print-join-command > join.sh
cat join.sh
ssh worker2 sudo bash -s < join.sh
```

```bash
kubectl wait --for=create node/worker2 --timeout=60s
kubectl wait --for=condition=Ready node/worker2 --timeout=90s
kubectl get nodes
```

## Question 16: Find out why no Pod gets a node

The events only say that the Pods were created. A scheduler that finds no place for a Pod would say so, which means that it never looked at them:

```bash
kubectl get events -n farm
kubectl get pods -n kube-system | grep scheduler
kubectl logs -n kube-system kube-scheduler-cp1 --tail=3
```

The API server answers `Unauthorized`: the certificate of the scheduler has run out.

```bash
ssh cp1
sudo kubeadm certs check-expiration 2> /dev/null | grep -E 'CERTIFICATE|scheduler'
sudo kubeadm certs renew scheduler.conf
```

The scheduler only reads the file when it starts. It is a static Pod, so stop its container, and the kubelet starts a new one:

```bash
sudo crictl stop $(sudo crictl ps -q --name kube-scheduler)
exit
```

```bash
kubectl rollout status deployment harvest -n farm --timeout=90s
```

## Question 17: Find out why nothing happens after a Deployment

The Pods of a Deployment are created in two steps, and both are the work of the controller manager. Here, there is not even a ReplicaSet:

```bash
kubectl get deployments,replicasets,pods -n harbour
kubectl get pods -n kube-system | grep controller-manager
kubectl logs -n kube-system kube-controller-manager-cp1 --tail=2
```

It does not find its kubeconfig file, because the name in its manifest is wrong:

```bash
ssh cp1
sudo ls /etc/kubernetes
sudo sed -i 's#/etc/kubernetes/controller.conf#/etc/kubernetes/controller-manager.conf#' /etc/kubernetes/manifests/kube-controller-manager.yaml
exit
```

The kubelet notices the change and starts the new version. A little later, the controller manager catches up on its work:

```bash
kubectl wait --for=create replicaset -l app=crane -n harbour --timeout=60s
kubectl rollout status deployment crane -n harbour --timeout=60s
```

## Question 18: Renew a certificate of a running API server

```bash
ssh cp1
sudo kubeadm certs check-expiration
```

Only `apiserver` runs out within days. Renew this one, and not `all`:

```bash
sudo kubeadm certs renew apiserver
```

The new file alone is not enough: the running API server can still show the old certificate. Stop its container, and the kubelet starts a new one. For a moment, `kubectl` does not work:

```bash
sudo crictl stop $(sudo crictl ps -q --name kube-apiserver)
until curl -skf -o /dev/null https://localhost:6443/readyz; do sleep 2; done
```

Look at what it really shows to its clients:

```bash
echo | openssl s_client -connect localhost:6443 2> /dev/null | openssl x509 -noout -enddate
exit
```

The API server would also notice the new file by itself after about a minute. Other components only read their certificate when they start, so a restart is the safe way.

## Question 19: Change a kubelet setting for good

kubeadm keeps the settings of all kubelets in a ConfigMap. Change it there first:

```bash
ssh cp1
kubectl get configmap kubelet-config -n kube-system -o yaml > kubelet-config.yaml
sed -i 's/^    kind: KubeletConfiguration$/&\n    maxPods: 60/' kubelet-config.yaml
kubectl replace -f kubelet-config.yaml
exit
```

You can also use `kubectl edit`. The nodes do not read the ConfigMap by themselves. `kubeadm` writes it into the file of each node, and the kubelet reads the file when it starts:

```bash
for node in cp1 worker1 worker2; do
  ssh -n $node 'sudo kubeadm upgrade node phase kubelet-config && sudo systemctl restart kubelet'
done
```

```bash
sleep 5
kubectl get nodes -o custom-columns=NAME:.metadata.name,PODS:.status.capacity.pods
```

If you only change `/var/lib/kubelet/config.yaml` on the nodes, the next upgrade overwrites it.

## Question 20: Correct what a CIS scan finds on the control plane

```bash
ssh cp1
sudo kube-bench run --benchmark cis-2.0 --targets master,node --check 1.1.15,1.3.2,1.4.1,4.1.9
```

The report also says how to correct each point. Two are about files that everybody can read:

```bash
sudo chmod 600 /etc/kubernetes/scheduler.conf /var/lib/kubelet/config.yaml
```

The other two are about profiling. It is meant for developers and shows details of a running program. Turn it off in both manifests:

```bash
sudo sed -i 's/^    - kube-controller-manager$/&\n    - --profiling=false/' /etc/kubernetes/manifests/kube-controller-manager.yaml
sudo sed -i 's/^    - kube-scheduler$/&\n    - --profiling=false/' /etc/kubernetes/manifests/kube-scheduler.yaml
sleep 20
sudo kube-bench run --benchmark cis-2.0 --targets master,node --check 1.1.15,1.3.2,1.4.1,4.1.9 | grep -E '^.(PASS|FAIL)'
exit
```

```bash
kubectl get pods -n kube-system | grep -E 'scheduler|controller-manager'
```

## Question 21: Find the program that was changed

```bash
ssh worker1
sha256sum -c checksums.txt
echo kubelet > changed.txt
exit
```

A changed program can show the right version and work as usual. Only its checksum gives it away.

Copy the original from the other node. Run this on the terminal:

```bash
ssh -n worker2 cat /usr/bin/kubelet | ssh worker1 'cat > kubelet'
```

Then replace the program, and restart it. Until then, the changed one is still in the memory of the machine:

```bash
ssh worker1
sudo install -m 755 kubelet /usr/bin/kubelet
sudo systemctl restart kubelet
sha256sum -c checksums.txt
rm kubelet
exit
```

## Question 22: Give a Pod its own kernel

Add the runtime to containerd. Its main file also reads the files in `/etc/containerd/conf.d`:

```bash
ssh worker2
sudo mkdir -p /etc/containerd/conf.d
sudo tee /etc/containerd/conf.d/gvisor.toml <<'EOF'
version = 3

[plugins.'io.containerd.cri.v1.runtime'.containerd.runtimes.runsc]
  runtime_type = 'io.containerd.runsc.v1'
EOF
sudo systemctl restart containerd
sudo crictl info | grep -A3 '"runsc"'
exit
```

A RuntimeClass makes the runtime available in Kubernetes. Only `worker2` has gVisor, so it also says where such Pods can run:

```bash
kubectl apply -f - <<'EOF'
apiVersion: node.k8s.io/v1
kind: RuntimeClass
metadata:
  name: gvisor
handler: runsc
scheduling:
  nodeSelector:
    kubernetes.io/hostname: worker2
EOF
kubectl patch deployment untrusted -n sandbox -p '{"spec": {"template": {"spec": {"runtimeClassName": "gvisor"}}}}'
kubectl rollout status deployment untrusted -n sandbox --timeout=90s
kubectl exec deployment/untrusted -n sandbox -- dmesg | head -3
```

The container sees the messages of gVisor instead of those of the real kernel.

## Question 23: Close the old ways into a node

Find the program behind the port, then the package behind the program:

```bash
ssh worker1
sudo ss -tlnp | grep 2121
systemctl status $(pgrep -f 'http.server 2121') --no-pager | head -3
dpkg -S old-file-share.service
sudo apt-get purge -y old-file-share
```

The setting for SSH is in a file of its own. If a setting appears more than once, the first one counts, so correct it there:

```bash
sudo grep -ri permitrootlogin /etc/ssh/sshd_config /etc/ssh/sshd_config.d
sudo sed -i 's/^PermitRootLogin.*/PermitRootLogin no/' /etc/ssh/sshd_config.d/05-old.conf
sudo sshd -t && sudo systemctl reload ssh
sudo sshd -T | grep -i permitrootlogin
```

`helper` has the right twice: from its group, and from a file of its own.

```bash
sudo -l -U helper
sudo gpasswd -d helper sudo
sudo rm /etc/sudoers.d/helper
sudo -l -U helper
exit
```

## Question 24: Let the cluster sign the certificates of the kubelets

Store the setting in the ConfigMap of kubeadm first, then write it to every node:

```bash
ssh cp1
kubectl get configmap kubelet-config -n kube-system -o yaml > kubelet-config.yaml
sed -i 's/^    kind: KubeletConfiguration$/&\n    serverTLSBootstrap: true/' kubelet-config.yaml
kubectl replace -f kubelet-config.yaml
exit
```

```bash
for node in cp1 worker1 worker2; do
  ssh -n $node 'sudo kubeadm upgrade node phase kubelet-config && sudo systemctl restart kubelet'
done
sleep 10
kubectl get csr
```

Kubernetes never approves these requests by itself. Check that each one comes from the node that it names, and then approve them:

```bash
signer=spec.signerName=kubernetes.io/kubelet-serving
kubectl get csr --field-selector $signer -o custom-columns=NAME:.metadata.name,FROM:.spec.username
kubectl get csr --field-selector $signer -o name | xargs kubectl certificate approve
sleep 5
kubectl get csr
```

```bash
ssh cp1
echo | openssl s_client -connect worker1:10250 -CAfile /etc/kubernetes/pki/ca.crt 2> /dev/null | grep 'Verify return code'
exit
```

The certificates are valid for a year. The kubelets then send new requests, which somebody has to approve again.

## Question 25: Find out which network plugin a node really uses

Kubernetes has no network of its own. A plugin provides it, and every cluster can use a different one. These steps work for all of them.

### Container runtime

```bash
kubectl get nodes -o wide
kubectl get node worker1 -o jsonpath='{.status.nodeInfo.containerRuntimeVersion}{"\n"}' > /tmp/exam/network/runtime.txt
```

### Configuration file

The container runtime reads the configuration of the plugin from a folder on the node. Ask the runtime for this folder, and look into it:

```bash
ssh worker1
sudo crictl info | grep -i confdir
sudo ls /etc/cni/net.d
exit
```

There are files of three plugins, but containerd uses only one. It takes the **first** file in alphabetical order that ends in `.conf`, `.conflist` or `.json`:

- `00-weave.conflist.old` comes first, but its ending is wrong.
- `10-calico.conflist` is the one.
- `20-flannel.conflist` comes too late. It is left from an older plugin.

```bash
echo /etc/cni/net.d/10-calico.conflist > /tmp/exam/network/file.txt
```

### Plugin

The first `type` in this file is the plugin. The entries after it, like `portmap`, only help.

```bash
ssh worker1
sudo cat /etc/cni/net.d/10-calico.conflist
sudo crictl info | jq -r '.cniconfig.Networks[] | select(.IFName == "eth0") | .Config.Plugins[0].Network.type'
exit
```

The last command shows what containerd has really loaded. You can use it to check your answer, or to find the plugin without looking at the files.

```bash
echo calico > /tmp/exam/network/plugin.txt
```

### DaemonSet

A plugin has to be on every node, so a DaemonSet usually installs it:

```bash
kubectl get daemonsets -A
echo kube-system/calico-node > /tmp/exam/network/daemonset.txt
```

`kube-proxy` is a DaemonSet too, but it takes care of Services, not of the network between Pods.

### Other plugins

| Plugin | Usual file | First `type` | DaemonSet |
|---|---|---|---|
| Calico | `10-calico.conflist` | `calico` | `calico-node` |
| Flannel | `10-flannel.conflist` | `flannel` | `kube-flannel-ds` |
| Cilium | `05-cilium.conflist` | `cilium-cni` | `cilium` |
| kindnet, in clusters made by kind | `10-kindnet.conflist` | `ptp` | `kindnet` |

- The `type` is the name of a program in `/opt/cni/bin`. It is not always the name of the product, as kindnet shows. The DaemonSet then tells you more.
- An older file that ends in `.conf` has only one plugin. Its `type` is at the top, without a list of `plugins`.
- k3s has Flannel built in, so there is no DaemonSet. It keeps the file in `/var/lib/rancher/k3s/agent/etc/cni/net.d`.
