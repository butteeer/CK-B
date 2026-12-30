# CKS Practice Questions - Solutions

## Question 1: Write an audit policy

An audit policy works like a list of filters. The API server goes through it from top to bottom and stops at the first rule that fits. That's why the order in the question matters as much as the rules.

### Write the policy
The [documentation](https://kubernetes.io/docs/tasks/debug/debug-cluster/audit/) has an example that you can copy and shorten.
```bash
cat > /tmp/exam/audit/policy.yaml <<'EOF'
apiVersion: audit.k8s.io/v1
kind: Policy
rules:
- level: None
  users: ["system:kube-proxy"]
  verbs: ["watch"]
- level: Metadata
  resources:
  - group: ""
    resources: ["secrets", "configmaps"]
- level: RequestResponse
  verbs: ["create", "update", "patch", "delete"]
  resources:
  - group: ""
    resources: ["pods"]
- level: Metadata
EOF
```
- `None` means "don't log". `Metadata` logs who did what and when. `RequestResponse` also logs the content that was sent and returned.
- The second rule has no `verbs`, so it covers all of them. If Secrets were logged with `RequestResponse`, everybody who can read the log could read the passwords.
- `group: ""` is the core group. Pods, Secrets and ConfigMaps belong to it.
- The last rule has no conditions, so it takes everything that is left.

### Check your work
```bash
kubectl annotate --local -f /tmp/exam/audit/policy.yaml checked=yes -o yaml
```
This doesn't send anything to the cluster. If the YAML has a mistake, you get an error, otherwise you see the four rules.

### Good to know
- On a kubeadm cluster, you pass the file to the API server with `--audit-policy-file` and set the log with `--audit-log-path`. Both paths also have to be mounted into its static Pod. Forgetting the mounts is the usual reason why the API server doesn't come back.

## Question 2: Let Pods talk to one namespace only

"May only open connections to" is about outgoing traffic, so you need `Egress`. The policy has two exceptions: the namespace `orders`, and DNS. Without the second one, the Pods couldn't even find the address of `web.orders`.

### Create the policy
```bash
kubectl apply -f - <<'EOF'
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: orders-only
  namespace: shopfront
spec:
  podSelector: {}
  policyTypes:
  - Egress
  egress:
  - to:
    - namespaceSelector:
        matchLabels:
          kubernetes.io/metadata.name: orders
  - to:
    - namespaceSelector:
        matchLabels:
          kubernetes.io/metadata.name: kube-system
    ports:
    - protocol: UDP
      port: 53
    - protocol: TCP
      port: 53
EOF
```
- These are two separate rules, each with its own `- to`. If you put both namespaces into one rule, the port limit would also apply to `orders`, and HTTP would be blocked.
- Every namespace has the label `kubernetes.io/metadata.name` with its own name. You don't have to add a label.

### Check your work
```bash
sleep 5
kubectl exec client -n shopfront -- wget -q -T 5 -O /dev/null http://web.orders && echo "orders: open"
kubectl exec client -n shopfront -- wget -q -T 5 -O /dev/null http://web.other || echo "other: blocked"
```
You see both messages.

## Question 3: Run untrusted code in a sandbox

A RuntimeClass is a name for a way to run containers. The `handler` is what the container runtime on the node calls it. `runsc` is the program of gVisor.

### Create the RuntimeClass
```bash
kubectl apply -f - <<'EOF'
apiVersion: node.k8s.io/v1
kind: RuntimeClass
metadata:
  name: gvisor
handler: runsc
EOF
```
There is no `spec` in this object. `handler` stands at the top level, and that's easy to get wrong from memory.

### Use it in the Deployment
```bash
kubectl patch deployment untrusted -n sandbox -p '{"spec":{"template":{"spec":{"runtimeClassName":"gvisor"}}}}'
```
The field belongs to the Pod, next to `containers`. A single container can't have its own runtime.

### Check your work
```bash
kubectl get runtimeclass
kubectl get deployment untrusted -n sandbox -o jsonpath='{.spec.template.spec.runtimeClassName}{"\n"}'
```
The new Pod stays in `ContainerCreating`, because no node knows `runsc`. The question announces this, so don't try to repair it.

### Good to know
- On a node with gVisor, run `dmesg` in the container. You see the messages of the gVisor kernel instead of those of the node, and that proves that the sandbox works.

## Question 4: Make a Deployment meet the restricted standard

You don't have to know the standard `restricted` by heart. When a Pod is refused, the message lists everything that is missing. Fix the list point by point.

### Read what is missing
```bash
kubectl describe replicaset -n vault | grep forbidden | tail -n 1
```
Four settings are named: `allowPrivilegeEscalation`, `capabilities`, `runAsNonRoot` and `seccompProfile`.

### Add the settings
```bash
kubectl patch deployment signer -n vault --patch '
spec:
  template:
    spec:
      securityContext:
        runAsNonRoot: true
        runAsUser: 1000
        seccompProfile:
          type: RuntimeDefault
      containers:
      - name: busybox
        securityContext:
          allowPrivilegeEscalation: false
          capabilities:
            drop: ["ALL"]
'
```
- The first block is for the whole Pod. `capabilities` and `allowPrivilegeEscalation` only exist on the container, so they have to be in the second one.
- `runAsNonRoot` only checks that the user isn't root. It doesn't choose one. BusyBox would start as root, so without `runAsUser` the container would be refused by the kubelet.

### Check your work
```bash
kubectl rollout status deployment signer -n vault --timeout=120s
kubectl exec deployment/signer -n vault -- id -u
```
The Deployment is ready, and the second command prints `1000`.

### Good to know
- `kubectl patch` shows the same warning as long as something is missing. No warning means that you are done.

## Question 5: Give a Pod a token that expires

The usual token of a Pod is made for the Kubernetes API. For another service, you ask for a token with a different audience: the receiver it is meant for. A `projected` volume can do that, and the kubelet renews the token in it.

### Create the Pod
```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: caller
  namespace: tokens
spec:
  serviceAccountName: caller
  automountServiceAccountToken: false
  containers:
  - name: caller
    image: busybox:1.36
    command: ["sleep", "3600"]
    volumeMounts:
    - name: vault-token
      mountPath: /var/run/vault
      readOnly: true
  volumes:
  - name: vault-token
    projected:
      sources:
      - serviceAccountToken:
          path: token
          audience: https://vault.example
          expirationSeconds: 600
EOF
```
- `automountServiceAccountToken: false` only switches off the default token. The one you mount yourself still works.
- The file is made of `mountPath` and `path`: `/var/run/vault` plus `token`.
- 600 seconds is the shortest time that Kubernetes allows.

### Check your work
```bash
kubectl wait pod caller -n tokens --for=condition=Ready --timeout=120s
kubectl exec caller -n tokens -- cat /var/run/vault/token | cut -d. -f2 | base64 -d 2>/dev/null; echo
kubectl exec caller -n tokens -- ls /var/run/secrets/kubernetes.io/serviceaccount || echo "no default token"
```
The middle part of a token is readable text. Look for `"aud":["https://vault.example"]` in it.

### Good to know
- The kubelet replaces the token before it expires. The application has to read the file again from time to time, not only at the start.

## Question 6: Find the account with too much power

"Everything in the whole cluster" is the ClusterRole `cluster-admin`. So don't go through the accounts, look for the bindings of this role.

### Find the binding
```bash
kubectl get clusterrolebindings -o wide | grep -E 'NAME|cluster-admin'
```
`-o wide` adds the columns with the users, groups and ServiceAccounts. The binding `nightly-report` belongs to `dev/reporter`. Its name sounds harmless, but the role counts.

### Take away the power and give back what is needed
```bash
echo reporter > /tmp/exam/admin/account.txt
kubectl delete clusterrolebinding nightly-report
kubectl create rolebinding dev-view --clusterrole=view --serviceaccount=dev:reporter -n dev
```
The last line looks odd, a RoleBinding with a **Cluster**Role. That's allowed and very useful: the rules come from the ClusterRole, but they only apply in the namespace of the RoleBinding.

### Check your work
```bash
kubectl auth can-i list pods --as=system:serviceaccount:dev:reporter -n dev
kubectl auth can-i list pods --as=system:serviceaccount:dev:reporter -n default
kubectl auth can-i '*' '*' -A --as=system:serviceaccount:dev:reporter
```
```output
yes
no
no
```

### Good to know
- Leave the binding `cluster-admin` alone. It comes with Kubernetes, and you would lock out the administrators.

## Question 7: Make a web server read-only

One field makes the filesystem read-only, but nginx wants to write its cache and its PID file. If you only set the field, the container crashes. So give it two empty folders to write to.

### Change the Deployment
```bash
kubectl patch deployment pages -n static --patch '
spec:
  template:
    spec:
      containers:
      - name: nginx
        securityContext:
          readOnlyRootFilesystem: true
        volumeMounts:
        - name: cache
          mountPath: /var/cache/nginx
        - name: run
          mountPath: /var/run
      volumes:
      - name: cache
        emptyDir: {}
      - name: run
        emptyDir: {}
'
```
A mounted volume isn't part of the root filesystem, so it stays writable. An `emptyDir` is new for every Pod, and whatever an attacker writes there is gone with it.

### Check your work
```bash
kubectl rollout status deployment pages -n static --timeout=120s
kubectl exec deployment/pages -n static -- touch /usr/share/nginx/html/x || echo "read-only"
```
The Deployment is ready, and `touch` fails with `Read-only file system`.

### Good to know
- For another image, you find the folders in the logs. The application names the file it could not write.

## Question 8: Only allow images from your registry

"Without any extra software" is the hint at ValidatingAdmissionPolicy, which is built into Kubernetes. It always takes two objects. The policy contains the rule, the binding says where it applies and what happens.

### Create the policy
The rule is written in CEL, a small language for conditions. If the result is `true`, the Pod is accepted.
```bash
kubectl apply -f - <<'EOF'
apiVersion: admissionregistration.k8s.io/v1
kind: ValidatingAdmissionPolicy
metadata:
  name: trusted-images
spec:
  failurePolicy: Fail
  matchConstraints:
    resourceRules:
    - apiGroups: [""]
      apiVersions: ["v1"]
      operations: ["CREATE", "UPDATE"]
      resources: ["pods"]
  validations:
  - expression: >-
      (object.spec.containers + object.spec.?initContainers.orValue([]))
      .all(c, c.image.startsWith('registry.k8s.io/'))
    message: Images must come from registry.k8s.io
EOF
```
- `object` is the Pod that somebody wants to create.
- `.all(c, ...)` has to be true for every container `c`. One wrong image is enough for a rejection.
- `.?initContainers.orValue([])` reads: take the init containers, or an empty list if there are none. If you forget the init containers, an attacker uses one of those.
- The slash at the end of `registry.k8s.io/` matters. Without it, `registry.k8s.io.evil.example` would pass.

### Create the binding
```bash
kubectl apply -f - <<'EOF'
apiVersion: admissionregistration.k8s.io/v1
kind: ValidatingAdmissionPolicyBinding
metadata:
  name: trusted-images
spec:
  policyName: trusted-images
  validationActions: ["Deny"]
  matchResources:
    namespaceSelector:
      matchLabels:
        images: trusted
EOF
```
A policy without a binding does nothing at all, and you get no warning about it.

### Check your work
The API server needs a few seconds to pick up the policy. `--dry-run=server` asks it for real, but creates nothing:
```bash
sleep 8
kubectl run good --image=registry.k8s.io/pause:3.9 -n production --dry-run=server
kubectl run bad --image=nginx -n production --dry-run=server || echo "rejected"
kubectl run other --image=nginx -n default --dry-run=server
```
Only the second one is rejected, with your message in the error.

### Good to know
- The temporary containers of `kubectl debug` come in through another resource, `pods/ephemeralcontainers`. This policy doesn't look at them.

## Question 9: Pin an image to its digest

A digest is calculated from the content of the image, so it can't point to anything else. You don't have to look it up in a registry. The running Pod knows which one it uses.

### Read the digest
```bash
DIGEST=$(kubectl get pods -n pinned -l app=gateway -o jsonpath='{.items[0].status.containerStatuses[0].imageID}' | sed 's/.*@//')
echo "$DIGEST"
```
`imageID` looks like `docker.io/library/nginx@sha256:...`. You need the part after the `@`.

### Use it in the Deployment
```bash
kubectl set image deployment gateway nginx=nginx@$DIGEST -n pinned
```
There is an `@` between name and digest, not a colon.

### Check your work
```bash
kubectl rollout status deployment gateway -n pinned --timeout=120s
kubectl get deployment gateway -n pinned -o jsonpath='{.spec.template.spec.containers[0].image}{"\n"}'
```
The image ends with `@sha256:` and 64 characters.

### Good to know
- `nginx:1.27-alpine@sha256:...` works too and is accepted. The tag is then only a note for people, the digest decides.

## Question 10: Take a password out of a Deployment

Move it in this order: create the Secret, mount it, and then remove the variable.

### Create the Secret
```bash
kubectl get deployment mailer -n mailer -o jsonpath='{.spec.template.spec.containers[0].env}{"\n"}'
kubectl create secret generic smtp --from-literal=password=tidal-otter-91 -n mailer
```

### Mount it and remove the variable
```bash
kubectl patch deployment mailer -n mailer --patch '
spec:
  template:
    spec:
      containers:
      - name: mailer
        volumeMounts:
        - name: smtp
          mountPath: /etc/smtp
          readOnly: true
      volumes:
      - name: smtp
        secret:
          secretName: smtp
          defaultMode: 0400
'
kubectl set env deployment mailer SMTP_PASSWORD- -n mailer
```
- The key `password` becomes the file name, so the full path is `/etc/smtp/password`.
- `0400` with the leading zero is an octal number, as with `chmod`. If you write `400`, it means something completely different.
- `kubectl set env` with a minus sign at the end removes a variable.

### Check your work
```bash
kubectl rollout status deployment mailer -n mailer --timeout=120s
kubectl exec deployment/mailer -n mailer -- cat /etc/smtp/password; echo
kubectl exec deployment/mailer -n mailer -- stat -L -c '%a' /etc/smtp/password
kubectl exec deployment/mailer -n mailer -- env | grep SMTP || echo "no variable"
```
The file has the password and the mode `400`, and the variable is gone. `-L` is needed because the file is a link.

### Good to know
- The password is still in the old ReplicaSets of the Deployment, and somebody may have copied it. In real life, you would change it now.

## Question 11: Allow access to a single Secret

A Role normally applies to all objects of a type. `--resource-name` narrows it down to one object with a certain name.

### Create the Role and the RoleBinding
```bash
kubectl create role web-tls-reader --verb=get --resource=secrets --resource-name=web-tls -n apps
kubectl create rolebinding web-tls-reader --role=web-tls-reader --serviceaccount=apps:web -n apps
```
Only `get`. The verb `list` is dangerous for Secrets, because the answer contains not only the names, but the content of the Secrets as well.

### Check your work
```bash
kubectl auth can-i get secret/web-tls --as=system:serviceaccount:apps:web -n apps
kubectl auth can-i get secret/root-password --as=system:serviceaccount:apps:web -n apps
kubectl auth can-i list secrets --as=system:serviceaccount:apps:web -n apps
```
```output
yes
no
no
```

## Question 12: Replace a certificate that is about to expire

The Ingress only knows the name of the Secret. If you replace the content and keep the name, you don't have to touch anything else.

### Create the certificate
```bash
cd /tmp/exam/tls
openssl req -x509 -newkey rsa:2048 -nodes -days 365 -keyout tls.key -out tls.crt \
  -subj /CN=checkout.example -addext subjectAltName=DNS:checkout.example
```
- `-x509` creates a finished, self-signed certificate instead of a request.
- `-nodes` leaves the key without a password. An Ingress controller couldn't type one in.
- Browsers only look at the alternative names, not at the `CN`. That's why `-addext` is needed.

### Put it into the Secret
```bash
kubectl create secret tls checkout-tls --cert=tls.crt --key=tls.key -n checkout-tls --dry-run=client -o yaml | kubectl apply -f -
```
`kubectl create` alone would fail, because the Secret exists already. This way, it only builds the YAML, and `apply` updates the Secret. A warning about a missing annotation is harmless.

### Check your work
```bash
kubectl get secret checkout-tls -n checkout-tls -o jsonpath='{.data.tls\.crt}' | base64 -d \
  | openssl x509 -noout -subject -enddate -ext subjectAltName
```
The end date is one year away, and `DNS:checkout.example` is there. Read the certificate from the Secret, as here, and not from your file. The one in the cluster counts.

## Question 13: Take rights away from users who are not signed in

Who isn't signed in belongs to the group `system:unauthenticated`. So search for the bindings that contain this group.

### Find the binding
```bash
kubectl get clusterrolebindings -o wide | grep -E 'NAME|unauthenticated'
kubectl describe clusterrole status-page
```
There are two: `system:public-info-viewer`, which has to stay, and `status-page`. The second command confirms that it allows `get` and `list` for Pods and Services.

### Delete it
```bash
kubectl delete clusterrolebinding status-page
```
Delete the binding, not the ClusterRole. `status-page-internal` uses the same ClusterRole for somebody else and would lose its rights.

### Check your work
```bash
kubectl get clusterrolebindings -o wide | grep unauthenticated
kubectl auth can-i list pods --as=system:anonymous --as-group=system:unauthenticated
```
Only `system:public-info-viewer` is left, and the answer is `no`.

## Question 14: Harden the settings of an API server

Three of the settings are already in the file with a bad value. Two are missing completely, and a missing setting isn't harmless: profiling, for example, is on by default. So change three lines and add two.

### Change the existing lines
```bash
cd /tmp/exam/apiserver
cp kube-apiserver.yaml /tmp/kube-apiserver.backup.yaml
sed -i 's/--anonymous-auth=true/--anonymous-auth=false/' kube-apiserver.yaml
sed -i 's/--authorization-mode=AlwaysAllow/--authorization-mode=Node,RBAC/' kube-apiserver.yaml
sed -i 's/--enable-admission-plugins=PodSecurity,LimitRanger/&,NodeRestriction/' kube-apiserver.yaml
```
- `Node` gives each kubelet only the rights for its own node, and `RBAC` is for everybody else.
- `NodeRestriction` joins the plugins that are already in the list, separated by a comma. In the `sed` command, `&` stands for the text that was found.

Use an editor if you prefer. But make a backup before you touch this file on a real node, and keep it out of `/etc/kubernetes/manifests`. The kubelet reads every file in there, the backup too.

### Add the missing lines
```bash
sed -i '/--secure-port=6443/a\        - --profiling=false\n        - --tls-min-version=VersionTLS12' kube-apiserver.yaml
```

### Check your work
```bash
diff /tmp/kube-apiserver.backup.yaml kube-apiserver.yaml
kubectl annotate --local -f kube-apiserver.yaml checked=yes -o name
```
`diff` shows three changed and two new lines, and nothing else. The last command prints the name of the Pod if the YAML is valid.

### Good to know
- The API server of a real cluster doesn't start after your change? `kubectl` is no help then. Look at the container with `crictl ps -a` and `crictl logs`, or in `/var/log/pods`.

## Question 15: Harden the settings of a kubelet

The kubelet has its own API, and through it you can run commands in containers. The four requirements belong to four places in the file. The second one is really two: checking a token is **authentication**, checking the rights is **authorization**.

### Correct the file
```bash
cat > /tmp/exam/kubelet/config.yaml <<'EOF'
apiVersion: kubelet.config.k8s.io/v1beta1
kind: KubeletConfiguration
address: 0.0.0.0
authentication:
  anonymous:
    enabled: false
  webhook:
    enabled: true
  x509:
    clientCAFile: /etc/kubernetes/pki/ca.crt
authorization:
  mode: Webhook
cgroupDriver: systemd
clusterDNS:
- 10.96.0.10
clusterDomain: cluster.local
protectKernelDefaults: true
readOnlyPort: 0
rotateCertificates: true
EOF
```
In an editor, you change four values and add one line. These are the changes:
- `anonymous.enabled: false` refuses requests without credentials.
- `webhook.enabled: true` lets the kubelet ask the API server whether a token is valid.
- `authorization.mode: Webhook` lets it ask what the user may do. With `AlwaysAllow`, every valid user could do everything.
- `readOnlyPort: 0` closes the port 10255.
- `protectKernelDefaults: true` is the new line. The kubelet then refuses to start with unexpected kernel settings, instead of changing them.

### Check your work
```bash
grep -nE 'enabled|mode|readOnlyPort|protectKernel' /tmp/exam/kubelet/config.yaml
kubectl annotate --local -f /tmp/exam/kubelet/config.yaml checked=yes -o yaml > /dev/null && echo "valid YAML"
```

### Good to know
- On a node, restart the kubelet after the change with `systemctl restart kubelet`, and check with `systemctl status kubelet` that it is running.

## Question 16: Work through a CIS benchmark report

The report is a to-do list. Go through the lines with `[FAIL]` one after the other. There are two kinds: wrong file permissions, and wrong options of a program.

### Collect the points
```bash
cd /tmp/exam/cis/node
grep FAIL ../report.txt
```

### Correct the permissions
Points 1.1.7, 1.1.13 and 4.1.9 want `600`, which means that only the owner may read and write:
```bash
chmod 600 etc/kubernetes/manifests/etcd.yaml etc/kubernetes/admin.conf var/lib/kubelet/config.yaml
```

### Correct the options
```bash
cd etc/kubernetes/manifests
sed -i 's/--client-cert-auth=false/--client-cert-auth=true/; s/--auto-tls=true/--auto-tls=false/' etcd.yaml
sed -i 's/--bind-address=0.0.0.0/--bind-address=127.0.0.1/' kube-controller-manager.yaml
sed -i '/--bind-address=/a\        - --profiling=false' kube-controller-manager.yaml
sed -i 's/--profiling=true/--profiling=false/' kube-scheduler.yaml
```
Look twice at 1.3.2. The controller manager has no line for `--profiling` at all. The default is on, so you have to **add** the option. For the scheduler, you only change the value.

### Check your work
```bash
grep -E 'profiling|bind-address|client-cert-auth|auto-tls' *.yaml
ls -l etcd.yaml ../admin.conf ../../../var/lib/kubelet/config.yaml
```
All three files show `-rw-------`, and no option from the report has its old value.

### Good to know
- In the exam, `kube-bench run --targets master --check 1.3.2` tests a single point again. It also prints how to repair it.

## Question 17: Change the key that encrypts Secrets

The order in this file decides everything. The first provider, with its first key, is used for **writing**. All others are only tried for **reading**. Now `identity` comes first, and that means "no encryption".

### Create the new key and rewrite the file
```bash
cd /tmp/exam/encryption
cat config.yaml
OLD=$(grep -A 1 'name: key-2025' config.yaml | awk '/secret:/ {print $2}')
NEW=$(head -c 32 /dev/urandom | base64)
cat > config.yaml <<EOF
apiVersion: apiserver.config.k8s.io/v1
kind: EncryptionConfiguration
resources:
- resources:
  - secrets
  providers:
  - aescbc:
      keys:
      - name: key-2026
        secret: $NEW
      - name: key-2025
        secret: $OLD
  - identity: {}
EOF
```
- `key-2026` is at the top of the list, so new Secrets get it.
- `key-2025` stays. If you remove it now, nobody can read the Secrets that were encrypted with it.
- `identity` moves to the end. It can still read the Secrets that are stored as plain text.
- The key has to be 32 bytes, **encoded with base64**. The 32 is the length before the encoding.

### Check your work
```bash
cat config.yaml
echo "$NEW" | base64 -d | wc -c
```
The second command prints `32`.

### Good to know
- Existing Secrets don't change by themselves. After the restart of the API server, you write them all again with `kubectl get secrets -A -o json | kubectl replace -f -`. After that, you can remove the old key.

## Question 18: Let a service decide which images may run

Three files form a chain: the API server gets `admission.yaml`, that one points to `backend.yaml`, and there is the address of the service. The paths have to be the ones on the **node**, `/etc/kubernetes/image-policy`, not those of your working folder.

### Set the address of the service
`backend.yaml` has the format of a kubeconfig, so `kubectl config` can change it:
```bash
cd /tmp/exam/image-policy
kubectl config set-cluster image-check --server=https://images.guard.example:8443/check --kubeconfig=backend.yaml
```

### Finish the configuration of the plugin
```bash
sed -i 's#kubeConfigFile: ""#kubeConfigFile: /etc/kubernetes/image-policy/backend.yaml#' admission.yaml
sed -i 's/defaultAllow: true/defaultAllow: false/' admission.yaml
```
`defaultAllow` decides what happens when the service doesn't answer. With `true`, an attacker would only have to make the service unreachable to run any image.

### Change the API server
The manifest needs four additions. This is what they look like:
```yaml
spec:
  containers:
  - name: kube-apiserver
    command:
    - --enable-admission-plugins=NodeRestriction,ImagePolicyWebhook
    - --admission-control-config-file=/etc/kubernetes/image-policy/admission.yaml
    volumeMounts:
    - name: image-policy
      mountPath: /etc/kubernetes/image-policy
      readOnly: true
  volumes:
  - name: image-policy
    hostPath:
      path: /etc/kubernetes/image-policy
      type: Directory
```
Add them in an editor, or with these commands:
```bash
sed -i 's/--enable-admission-plugins=NodeRestriction/&,ImagePolicyWebhook/' kube-apiserver.yaml
sed -i '/--enable-admission-plugins=/a\        - --admission-control-config-file=/etc/kubernetes/image-policy/admission.yaml' kube-apiserver.yaml
sed -i '/^      volumeMounts:/a\        - name: image-policy\n          mountPath: /etc/kubernetes/image-policy\n          readOnly: true' kube-apiserver.yaml
sed -i '/^  volumes:/a\    - name: image-policy\n      hostPath:\n        path: /etc/kubernetes/image-policy\n        type: Directory' kube-apiserver.yaml
```
The mount is easy to forget. The API server runs in a container and sees no files of the node unless you mount them.

### Check your work
```bash
grep -E 'kubeConfigFile|defaultAllow' admission.yaml
grep server: backend.yaml
grep -n -A 3 'image-policy' kube-apiserver.yaml
kubectl annotate --local -f kube-apiserver.yaml checked=yes -o name
```
The last command prints the name of the Pod if the YAML is still valid.

## Question 19: Set Pod security rules for a whole cluster

You know the three modes from the labels of a namespace: `enforce`, `warn` and `audit`. Here, the same three are written into a file for the API server, and they apply wherever a namespace has no labels of its own.

### Write the configuration
Take the example from the [documentation](https://kubernetes.io/docs/tasks/configure-pod-container/enforce-standards-admission-controller/) and change the values.
```bash
cat > /tmp/exam/pod-security/admission.yaml <<'EOF'
apiVersion: apiserver.config.k8s.io/v1
kind: AdmissionConfiguration
plugins:
- name: PodSecurity
  configuration:
    apiVersion: pod-security.admission.config.k8s.io/v1
    kind: PodSecurityConfiguration
    defaults:
      enforce: baseline
      enforce-version: latest
      warn: restricted
      warn-version: latest
      audit: restricted
      audit-version: latest
    exemptions:
      usernames: []
      runtimeClasses: []
      namespaces: ["kube-system"]
EOF
```
There is an object inside another object. The outer one is the general configuration for admission plugins, the inner one belongs to `PodSecurity`. Each has its own `apiVersion` and `kind`.

`enforce` refuses Pods. `warn` shows a message to the user, and `audit` makes an entry in the log. With `restricted` for the last two, you see in advance what a stricter rule would break.

### Check your work
```bash
kubectl annotate --local -f /tmp/exam/pod-security/admission.yaml checked=yes -o yaml
```
If the output shows all your values, the YAML is valid.

### Good to know
- The API server gets the file with `--admission-control-config-file`. If a namespace has labels, they win over these defaults.

## Question 20: Follow an attacker through the audit log

Every line of the log is a JSON object, so `jq` is the right tool. Start with what you know: the company's addresses begin with `10.`. Whatever comes from another address is the attacker.

### Find the address
```bash
cd /tmp/exam/audit-log
head -n 1 audit.log | jq .
IP=$(jq -r '.sourceIPs[0]' audit.log | grep -v '^10\.' | sort -u)
echo "$IP" | tee ip.txt
```
The first command shows you which fields there are. That's always the first step with a log you don't know.

### Show everything the attacker did
```bash
jq -r --arg ip "$IP" 'select(.sourceIPs[0] == $ip)
  | "\(.verb) \(.objectRef.resource) \(.objectRef.namespace)/\(.objectRef.name) \(.responseStatus.code)"' audit.log
```
The number at the end is the answer of the API server:
- `200` means that it worked. Only one of the Secrets has it.
- `403` means refused. These Secrets are safe.
- `201` means created. That's the binding you are looking for.
- `409` means that the object existed already. The attacker has tried this name too, but didn't create anything.

### Save the Secret and delete the binding
```bash
jq -r --arg ip "$IP" 'select(.sourceIPs[0] == $ip and .verb == "get" and .responseStatus.code == 200)
  | "\(.objectRef.namespace)/\(.objectRef.name)"' audit.log | tee secret.txt
BINDING=$(jq -r --arg ip "$IP" 'select(.sourceIPs[0] == $ip and .responseStatus.code == 201) | .objectRef.name' audit.log)
kubectl describe clusterrolebinding "$BINDING"
kubectl delete clusterrolebinding "$BINDING"
```
You can also read the names from the list above and type them. `describe` shows that the binding gives away `cluster-admin`, so you have the right one.

### Check your work
```bash
head ip.txt secret.txt
kubectl get clusterrolebindings | grep -E 'node-metrics|addon-health|kube-dns-refresh'
```
Three similar bindings are left. All of them belong to the company.

### Good to know
- Deleting the binding isn't the end in a real case. The stolen Secret needs a new value, and the token of the ServiceAccount `ci-runner` has to become invalid.

## Question 21: Stop the workload behind a Falco alert

You are looking for one line among many. The file `/etc/shadow` appears in it, so search for that.

### Find the alert
```bash
cd /tmp/exam/falco
grep /etc/shadow alerts.json | jq .
```
You need two fields from it: `rule`, and `k8s.pod.name` below `output_fields`.

### Save the rule
```bash
jq -r 'select(.output_fields["fd.name"] == "/etc/shadow") | .rule' alerts.json > rule.txt
```
A name with a dot in it, like `fd.name`, has to be in square brackets and quotes. Otherwise, `jq` looks for `name` inside of `fd`.

### Stop the Deployment
```bash
POD=$(jq -r 'select(.output_fields["fd.name"] == "/etc/shadow") | .output_fields["k8s.pod.name"]' alerts.json)
echo "$POD"
kubectl scale deployment "${POD%-*-*}" --replicas=0 -n thumbnails
```
A Pod is called like its Deployment, with two random parts at the end. `${POD%-*-*}` cuts them off. If you only deleted the Pod, the Deployment would start a new one at once.

### Check your work
```bash
cat rule.txt
kubectl get deployments -n thumbnails
```
The rule is `Sensitive file opened by an unknown program`. One Deployment shows `0/0`, the other two `1/1`.

## Question 22: Write a Falco rule

The macros in the file do most of the work. `spawned_process` means "a program has started", and `container` means "in a container". You only add which programs you mean.

### Add the list and the rule
```bash
cat /tmp/exam/falco/rules.yaml
cat >> /tmp/exam/falco/rules.yaml <<'EOF'

- list: package_managers
  items: [apk, apt, apt-get, dnf, yum]

- rule: Package manager in container
  desc: Somebody installs software in a running container
  condition: spawned_process and container and proc.name in (package_managers)
  output: Package manager started (pod=%k8s.pod.name namespace=%k8s.ns.name command=%proc.cmdline)
  priority: WARNING
EOF
```
Use `>>` with two arrows. A single one would overwrite the macros.

The existing rule `Shell in container` is a good template. Copy it and change the condition. It also has `proc.tty != 0`, which means "somebody is typing". Leave that out, because a script that installs software should be reported too.

### Check your work
```bash
docker run --rm -v /tmp/exam/falco:/rules --entrypoint falco falcosecurity/falco:0.41.3 -V /rules/rules.yaml
```
Look for `/rules/rules.yaml: Ok`. If a macro or a list is misspelled, Falco names it here.

### Good to know
- On a node with Falco, your own rules belong in `/etc/falco/falco_rules.local.yaml`. The file with the standard rules is overwritten by updates.

## Question 23: Isolate a compromised Pod

Deleting the Pod would be easy, but then the traces are gone too. Instead, you take away its labels. The Deployment and the Service both find it only by `app=portal`, and without this label it stands alone.

### Find the Pod
Compare the processes. The loop hides those of nginx, so in a healthy Pod only `ps` itself is left:
```bash
for POD in $(kubectl get pods -n portal -l app=portal -o name); do
  echo "$POD"
  kubectl exec $POD -n portal -- ps | grep -v nginx
done
```
In one of them runs `/tmp/.cache/kworkerd`. The name imitates a process of the kernel, but such a process would never be started from `/tmp`.
```bash
for POD in $(kubectl get pods -n portal -l app=portal -o name); do
  kubectl exec $POD -n portal -- ps | grep -q '[k]workerd' && BAD=$POD
done
echo "$BAD"
```

### Prepare the NetworkPolicy
```bash
kubectl apply -f - <<'EOF'
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: quarantine
  namespace: portal
spec:
  podSelector:
    matchLabels:
      quarantine: "true"
  policyTypes:
  - Ingress
  - Egress
EOF
```
Both directions are listed, and there is no rule for either. So nothing is allowed. `"true"` needs quotes, because labels are always text.

Create it before you set the label. Then the Pod is cut off at the same moment.

### Move the Pod into quarantine
```bash
kubectl label $BAD quarantine=true app- -n portal
```
`app-` with the minus sign removes the label `app`.

### Check your work
```bash
kubectl rollout status deployment portal -n portal --timeout=120s
kubectl get pods -n portal --show-labels
kubectl get endpoints portal -n portal
```
There are four Pods: three with `app=portal`, one of them new, and the one with `quarantine=true`. The Service only has three addresses.

### Good to know
- `kubectl exec` still works on the isolated Pod. The security team can look into it, although it has no network.

## Question 24: Use your own seccomp profile

seccomp filters which calls a program may make to the kernel. For a profile of your own, the type is `Localhost`. The catch is the path: it isn't the full path on the node.

### Set the profile
```bash
kubectl patch deployment converter -n converter --patch '
spec:
  template:
    spec:
      containers:
      - name: converter
        securityContext:
          seccompProfile:
            type: Localhost
            localhostProfile: profiles/converter.json
'
```
The kubelet has a fixed folder for profiles, `/var/lib/kubelet/seccomp`. Your path starts from there, so only `profiles/converter.json` is left. With the full path, the API server refuses the Pod.

### Check your work
```bash
kubectl rollout status deployment converter -n converter --timeout=120s
sleep 5
kubectl logs deployment/converter -n converter --tail=2
```
The log says `creating folders is blocked`.

### Good to know
- The profile has to be on every node where the Pod may run. If it's missing, the container stays in `CreateContainerError`, and the message names the file.

## Question 25: Prepare an AppArmor profile for a Pod

AppArmor restricts what a program may do with files. Two files have to fit together here: the profile with its rules, and the Pod, which refers to the profile by its **name**.

### Finish the profile
```bash
cat > /tmp/exam/apparmor/scanner-readonly <<'EOF'
profile scanner-readonly flags=(attach_disconnected) {
  file,

  # No file may be written
  deny /** w,
}
EOF
```
- `file,` still allows everything that has to do with files. The new rule takes writing away again, because `deny` always wins in AppArmor.
- `/**` stands for all files in all folders. With a single star, only the files directly in `/` would be meant.
- Every rule ends with a comma, the last one too.

### Use it in the Pod
```bash
cat > /tmp/exam/apparmor/pod.yaml <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: scan
  namespace: scans
spec:
  containers:
  - name: scanner
    image: busybox:1.36
    command: ["sleep", "86400"]
    securityContext:
      appArmorProfile:
        type: Localhost
        localhostProfile: scanner-readonly
  - name: report
    image: nginx:1.27-alpine
    securityContext:
      appArmorProfile:
        type: RuntimeDefault
EOF
```
`Localhost` means that the profile is loaded on the node. `localhostProfile` is the name behind the word `profile`, not the name of the file. Here, both happen to be the same.

### Check your work
```bash
kubectl apply --dry-run=server -f /tmp/exam/apparmor/pod.yaml
```
```output
pod/scan created (server dry run)
```

### Good to know
- On a node, `apparmor_parser -q <file>` loads a profile, and `aa-status` lists what is loaded.
- Older texts use the annotation `container.apparmor.security.beta.kubernetes.io/<container>`. The field in the security context replaces it since Kubernetes 1.30.

## Question 26: Take away the access to the node

Read the Pod template and ask for every line: does a program that prints a list need this? Whatever begins with `host`, and `privileged`, has to go.

### Look for the dangerous settings
```bash
kubectl get deployment inventory -n agents -o yaml | grep -E 'host|privileged|runAsUser|mountPath|path:'
```
There are five: `hostNetwork`, `hostPID` and `hostIPC` share the network, the processes and the memory of the node. The `hostPath` volume shows all its files. And `privileged` removes nearly every barrier between the container and the node.

### Remove them and add the restrictions
In a patch, `null` deletes a field:
```bash
kubectl patch deployment inventory -n agents --patch '
spec:
  template:
    spec:
      hostNetwork: null
      hostPID: null
      hostIPC: null
      volumes: null
      containers:
      - name: inventory
        volumeMounts: null
        securityContext:
          privileged: null
          runAsUser: 10001
          allowPrivilegeEscalation: false
          capabilities:
            drop: ["ALL"]
'
```
With `kubectl edit`, you delete the lines instead. Remove the volume **and** its mount. If only one of them is left, the API server refuses the change.

### Check your work
```bash
kubectl rollout status deployment inventory -n agents --timeout=120s
kubectl exec deployment/inventory -n agents -- id -u
kubectl exec deployment/inventory -n agents -- ps
kubectl logs deployment/inventory -n agents
```
The user is `10001`. `ps` only shows the processes of the container and no longer those of the node. The log still says `list sent`, so the program works without any of it.

### Good to know
- A Pod with `hostPID` and `privileged` can become root on the node with a single command. In a review, look for this combination first.

## Question 27: Replace a token that never expires

A token of a ServiceAccount can't be blocked on its own. But this one comes from a Secret, and it's only valid as long as the Secret exists. So delete the Secret, not the ServiceAccount.

### Find and delete the Secret
```bash
kubectl get secrets -n deploy-bot
kubectl describe secret deployer-login -n deploy-bot | grep -E 'Type|Annotations'
kubectl delete secret deployer-login -n deploy-bot
```
You recognize it by its type, `kubernetes.io/service-account-token`. The annotation tells you which ServiceAccount it belongs to. Leave `chat-webhook` alone, it is an ordinary Secret.

### Create a token that expires
```bash
kubectl create token deployer --duration=1h -n deploy-bot > /tmp/exam/tokens/deployer.txt
```
This token isn't stored anywhere in the cluster. The file is the only copy.

### Stop the automatic tokens
```bash
kubectl patch serviceaccount default -n deploy-bot -p '{"automountServiceAccountToken":false}'
```
The field stands at the top level of a ServiceAccount. There is no `spec`.

### Check your work
```bash
kubectl get secrets -n deploy-bot
kubectl auth whoami --token="$(cat /tmp/exam/tokens/deployer.txt)"
kubectl get serviceaccount default -n deploy-bot -o jsonpath='{.automountServiceAccountToken}{"\n"}'
```
Only `chat-webhook` is left, and the last command prints `false`.

### Good to know
- A Pod can still ask for a token with `automountServiceAccountToken: true` in its own `spec`. The setting of the Pod wins.

## Question 28: Take away rights that lead to more rights

Some rights are dangerous although they look small, because you can use them to get others. And there is a second trap: this ClusterRole is put together from others by a label. You have to change the parts.

### Find the parts
```bash
kubectl get clusterrole helpdesk -o yaml | grep -A 4 aggregationRule
kubectl describe clusterroles -l company.example/part-of=helpdesk
```
`aggregationRule` names the label. Three ClusterRoles have it. Compare their rules with the list in the question. These go too far:
- `impersonate` on users, groups and ServiceAccounts: a member could act as an administrator.
- `create` on `serviceaccounts/token`: a member could get a token of any ServiceAccount and use its rights.
- `create` on Roles and RoleBindings, `escalate` and `bind`: with these, a member could give away rights they don't have themselves.

`support-pods` only has what the helpdesk needs. It stays as it is.

### Rewrite the two others
```bash
kubectl apply -f - <<'EOF'
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: support-roles
  labels:
    company.example/part-of: helpdesk
rules:
- apiGroups: ["rbac.authorization.k8s.io"]
  resources: ["roles", "rolebindings"]
  verbs: ["get", "list", "watch"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: support-accounts
  labels:
    company.example/part-of: helpdesk
rules:
- apiGroups: [""]
  resources: ["serviceaccounts"]
  verbs: ["get", "list", "watch"]
EOF
```
Keep the label. Without it, the rules would disappear from `helpdesk` completely, and the group couldn't look at Roles any more.

### Check your work
```bash
sleep 3
kubectl describe clusterrole helpdesk
kubectl auth can-i impersonate users --as=dora --as-group=helpdesk
kubectl auth can-i delete pods --as=dora --as-group=helpdesk
```
The rules of `helpdesk` have changed by themselves. The answers are `no` and `yes`. A warning that users aren't bound to a namespace is harmless.

### Good to know
- For groups, `kubectl auth can-i` needs `--as` as well. The name can be anything.

## Question 29: Separate two teams in one cluster

Four objects, each for one danger: the label keeps out dangerous Pods, the quota stops one team from using up everything, the LimitRange fills in missing requests, and the NetworkPolicy separates the network. Both namespaces get exactly the same, so use a loop.

### Create everything in both namespaces
```bash
for TEAM in team-red team-blue; do
kubectl label namespace $TEAM pod-security.kubernetes.io/enforce=baseline
kubectl apply -n $TEAM -f - <<'EOF'
apiVersion: v1
kind: LimitRange
metadata:
  name: team
spec:
  limits:
  - type: Container
    defaultRequest:
      cpu: 50m
      memory: 64Mi
---
apiVersion: v1
kind: ResourceQuota
metadata:
  name: team
spec:
  hard:
    pods: "10"
    requests.cpu: "2"
    requests.memory: 2Gi
---
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: same-namespace
spec:
  podSelector: {}
  policyTypes:
  - Ingress
  ingress:
  - from:
    - podSelector: {}
EOF
done
```
- There is no `namespace` in the manifests. It comes from `-n`, so the same text works for both teams.
- The quota and the LimitRange belong together. Once a quota limits the requests, a Pod without requests is refused. The LimitRange adds the missing values before that happens.
- In the LimitRange, `defaultRequest` is the request. `default` would be the **limit**.
- The two empty `podSelector` fields read as: all Pods here accept connections from all Pods here. A `podSelector` without a `namespaceSelector` never reaches into another namespace.

### Check your work
```bash
sleep 5
kubectl describe quota,limitrange -n team-red
kubectl exec client -n team-red -- wget -T 2 -qO- http://web.team-red | grep title
kubectl exec client -n team-red -- wget -T 2 -qO- http://web.team-blue || echo "blocked"
```
The team reaches its own web server, but not the one of the other team.

## Question 30: Only deploy what the publisher has signed

A signature is made with the private key of the publisher and checked with the public one. It fails in both cases that you are looking for: when the file was changed, and when somebody else has signed it.

### Check the three signatures
```bash
cd /tmp/exam/release
for FILE in notes-*.yaml; do
  echo "$FILE: $(openssl dgst -sha256 -verify publisher.pub -signature $FILE.sig $FILE 2>&1 | head -n 1)"
done
```
One file is `Verified OK`, the other two have a `Verification failure`. Don't try to find the difference by reading the files. The one that was signed by a stranger looks perfectly fine.

### Reject two, apply one
```bash
rm -f rejected.txt
for FILE in notes-*.yaml; do
  if openssl dgst -sha256 -verify publisher.pub -signature $FILE.sig $FILE > /dev/null 2>&1; then
    kubectl apply -f $FILE
  else
    echo $FILE >> rejected.txt
  fi
done
```
By hand, it's three commands: two times `echo`, and once `kubectl apply` with the right file.

### Check your work
```bash
cat rejected.txt
kubectl rollout status deployment notes -n release --timeout=120s
kubectl get deployment notes -n release --show-labels
```
Two names are in the file, and the label `version` of the Deployment is the third version.

### Good to know
- For container images, `cosign verify --key` does the same.

## Question 31: Find an image with a vulnerable library

An SBOM is the list of ingredients of an image. Create one for each of the three images, and then search the lists for `libxml2`.

### Create the lists
```bash
cd /tmp/exam/sbom
kubectl get deployments -n catalog -o wide
for NAME in covers prices search; do
  IMAGE=$(kubectl get deployment $NAME -n catalog -o jsonpath='{.spec.template.spec.containers[0].image}')
  docker run --rm anchore/syft:v1.32.0 -q registry:$IMAGE -o spdx-json > $NAME.json
done
```
`-o wide` shows which Deployment uses which image. Name the files after the Deployments, then you know right away what to scale down.

### Search for the library
```bash
grep -l '"libxml2"' covers.json prices.json search.json
NAME=$(grep -l '"libxml2"' covers.json prices.json search.json | cut -d. -f1)
mv $NAME.json affected.json
jq -r 'first(.packages[] | select(.name == "libxml2") | .versionInfo)' affected.json > version.txt
```
`grep -l` only prints the names of the files that contain the text. In the SPDX format, the version of a package is in the field `versionInfo`.

### Stop the affected Deployment
```bash
kubectl scale deployment $NAME --replicas=0 -n catalog
```

### Check your work
```bash
cat version.txt
kubectl get deployments -n catalog
```
You see a version number, and only one Deployment has `0/0`.

### Good to know
- Two of the images are "slim" variants. They leave out the libraries that a plain web server doesn't need, and here you see what that's good for.
- If you keep the SBOMs of all your images, you can answer such a question within seconds, without a single scan.

## Question 32: Update the images with a known hole

You have to scan every image. Judging by the version number doesn't work here, and that is the trap: the hole isn't in nginx, it's in the OpenSSL that is packed into the image.

### Scan the images
```bash
kubectl get deployments -n storefront -o wide
for NAME in cart checkout reviews; do
  IMAGE=$(kubectl get deployment $NAME -n storefront -o jsonpath='{.spec.template.spec.containers[0].image}')
  docker run --rm -v trivy:/root/.cache aquasec/trivy:0.67.2 image -q --scanners vuln --severity CRITICAL $IMAGE \
    | grep -q CVE-2021-3711 && echo $NAME
done > /tmp/exam/trivy/affected.txt
cat /tmp/exam/trivy/affected.txt
```
The loop scans one image after the other and writes down the name if the number of the hole appears in the result. The volume `trivy` keeps the database, so only the first scan has to download it.

There are two names in the file. The image `1.20.1` is not affected, although `1.21.0` with its higher number is.

### Update the affected Deployments
```bash
for NAME in $(cat /tmp/exam/trivy/affected.txt); do
  kubectl set image deployment $NAME nginx=nginx:1.27-alpine -n storefront
done
```

### Check your work
```bash
for NAME in cart checkout reviews; do
  kubectl rollout status deployment $NAME -n storefront --timeout=120s
done
kubectl get deployments -n storefront -o wide
```
Two Deployments have `nginx:1.27-alpine`, one still has `nginx:1.20.1-alpine`.

### Good to know
- In the exam, you scan with an installed `trivy image <image>`. Limit the output with `--severity`, otherwise it is far too long to read.

## Question 33: Correct a manifest with KubeLinter

Each finding names the problem and also says how to solve it. So run the tool, work through the list, and run it again.

### See what is wrong
```bash
docker run --rm -v /tmp/exam/lint:/lint stackrox/kube-linter:v0.8.3 lint /lint/feedback.yaml || true
```
You find these points:
- The image has the tag `latest`.
- The container is privileged, may run as root, and its filesystem is writable.
- Requests and limits for CPU and memory are missing.
- The Service doesn't fit any Deployment. Its selector is `feedbacks`, with an `s` too many. This isn't about security, the application couldn't be reached.

### Correct the file
```bash
cat > /tmp/exam/lint/feedback.yaml <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: feedback
  namespace: feedback
spec:
  replicas: 1
  selector:
    matchLabels:
      app: feedback
  template:
    metadata:
      labels:
        app: feedback
    spec:
      containers:
      - name: web
        image: busybox:1.36
        command: ["httpd", "-f", "-p", "8080", "-h", "/www"]
        ports:
        - containerPort: 8080
        resources:
          requests:
            cpu: 10m
            memory: 16Mi
          limits:
            cpu: 100m
            memory: 32Mi
        securityContext:
          allowPrivilegeEscalation: false
          readOnlyRootFilesystem: true
          runAsNonRoot: true
          runAsUser: 10001
          capabilities:
            drop: ["ALL"]
        volumeMounts:
        - name: page
          mountPath: /www
      volumes:
      - name: page
        configMap:
          name: page
---
apiVersion: v1
kind: Service
metadata:
  name: feedback
  namespace: feedback
spec:
  selector:
    app: feedback
  ports:
  - port: 80
    targetPort: 8080
EOF
```
`runAsNonRoot` alone would satisfy the tool, but the container wouldn't start, because this image uses root by default. `runAsUser` gives it another user. The question says that any user will do.

### Apply it
```bash
kubectl apply -f /tmp/exam/lint/feedback.yaml
```

### Check your work
```bash
docker run --rm -v /tmp/exam/lint:/lint stackrox/kube-linter:v0.8.3 lint /lint/feedback.yaml
kubectl rollout status deployment feedback -n feedback --timeout=120s
kubectl wait pod client -n feedback --for=condition=Ready --timeout=60s
sleep 3
kubectl exec client -n feedback -- wget -T 2 -qO- http://feedback; echo
```
KubeLinter reports `No lint errors found!`, and the page says `Tell us what you think`.

## Question 34: Judge manifests with Kubesec

The score is the shortcut. A negative number means that at least one setting is critical, and the report tells you which one.

### Compare the scores
```bash
cd /tmp/exam/kubesec
for FILE in api.yaml mail.yaml worker.yaml; do
  echo "$FILE $(docker run --rm -i kubesec/kubesec:v2 scan /dev/stdin < $FILE | jq '.[0].score')"
done | tee scores.txt
```
The output of Kubesec is long JSON. `jq` only takes the score from it. One of the three is negative.

### Read the critical points
```bash
FILE=$(awk '$2 < 0 {print $1}' scores.txt)
echo $FILE > critical.txt
docker run --rm -i kubesec/kubesec:v2 scan /dev/stdin < $FILE | jq '.[0].scoring.critical'
```
There are two:
- `hostPID: true` shows the container all processes of the node.
- The capability `SYS_ADMIN` allows so much that the container is almost as powerful as a privileged one.

### Remove them and save the new report
```bash
sed -i '/hostPID/d; /capabilities:/d; /SYS_ADMIN/d' $FILE
docker run --rm -i kubesec/kubesec:v2 scan /dev/stdin < $FILE > report.json
```
Everything else stays. Kubesec has more advice in the part `advise`, but the question doesn't ask for that.

### Check your work
```bash
cat $FILE
jq '.[0].score' report.json
```
The score is positive now, and the manifest still has its limits and its user.

## Question 35: Build an image without secrets

An image is made of layers, and none of them is ever forgotten. If you copy a key into it and delete it in a later step, it's still in the earlier layer. The only solution is never to put it in.

### See where the key is
```bash
cd /tmp/exam/build
cat Dockerfile
ls -A
```
It's in two places: as a variable in the line `ENV`, and in the file `.env`. The second one is easy to miss, because `COPY . /app` copies everything, hidden files too.

### Rewrite the Dockerfile and build the image
```bash
cat > Dockerfile <<'EOF'
FROM busybox:1.36
WORKDIR /app
COPY server.sh ./
COPY public ./public
USER 10001
EXPOSE 8080
CMD ["sh", "/app/server.sh"]
EOF
docker build -t status-page:2.0 .
```
- The two `COPY` lines name what you want. A list of what you **don't** want always misses something.
- `COPY public ./public` needs the target folder. With `COPY public ./`, only the content would be copied.
- `USER` comes after `COPY`. The files belong to root then, and the user `10001` can read but not change them.

### Check your work
```bash
docker run --rm --entrypoint find status-page:2.0 /app -type f
docker run --rm --entrypoint id status-page:2.0 -u
docker history --no-trunc status-page:2.0 | grep -c 'API_KEY' || true
```
You see the two files `server.sh` and `public/index.html`, the user `10001`, and `0` matches in the history.

### Good to know
- The key comes in when the container starts: `docker run -e API_KEY=...`. In a cluster, it would come from a Secret.
- A file `.dockerignore` with `.env` in it is a second line of defense.
- The old key was in an image that others may have. It has to be replaced.

## Question 36: Only allow encrypted connections with Istio

Two objects of the same type, one general and one more precise. The mode `STRICT` only accepts mutual TLS, `PERMISSIVE` accepts both, encrypted and not. So the exception is `PERMISSIVE`, not `DISABLE`.

### Create both objects
```bash
kubectl apply -f - <<'EOF'
apiVersion: security.istio.io/v1
kind: PeerAuthentication
metadata:
  name: default
  namespace: mesh-shop
spec:
  mtls:
    mode: STRICT
---
apiVersion: security.istio.io/v1
kind: PeerAuthentication
metadata:
  name: payment
  namespace: mesh-shop
spec:
  selector:
    matchLabels:
      app: payment
  mtls:
    mode: STRICT
  portLevelMtls:
    "9090":
      mode: PERMISSIVE
EOF
```
- Without a `selector`, the first object applies to all Pods in the namespace.
- The second one repeats `STRICT` for the other ports of `payment`. That keeps them closed, even if somebody relaxes the rule for the namespace later.
- `"9090"` is the name of a field here, so it needs quotes. It's the port of the Pod, not of the Service.

### Check your work
```bash
kubectl get peerauthentications -n mesh-shop
kubectl get peerauthentication payment -n mesh-shop -o jsonpath='{.spec}{"\n"}'
```
Both objects are listed, and the second command shows the exception for port `9090`.

### Good to know
- Mutual TLS means that both sides show a certificate. With normal TLS, only the server does.
- An object called `default` in the namespace of Istio itself, usually `istio-system`, applies to the whole mesh.

## Question 37: Let Pods prove who they are with Cilium

A CiliumNetworkPolicy looks similar to a NetworkPolicy, but the fields have other names. Translate them one by one: `podSelector` becomes `endpointSelector`, `from` becomes `fromEndpoints`, and `ports` becomes `toPorts`.

### Create the policy
`kubectl explain ciliumnetworkpolicy.spec --recursive` shows the structure.
```bash
kubectl apply -f - <<'EOF'
apiVersion: cilium.io/v2
kind: CiliumNetworkPolicy
metadata:
  name: ledger
  namespace: mesh-bank
spec:
  endpointSelector:
    matchLabels:
      app: ledger
  ingress:
  - fromEndpoints:
    - matchLabels:
        app: payments
    toPorts:
    - ports:
      - port: "8443"
        protocol: TCP
    authentication:
      mode: required
EOF
```
- `fromEndpoints`, `toPorts` and `authentication` belong to the same rule. There is only one dash below `ingress`. With more dashes, you would have several rules, and one of them would be enough to get in.
- The port is a text here and needs quotes, unlike in a normal NetworkPolicy.
- `authentication.mode: required` is the mutual authentication.

### Check your work
```bash
kubectl get ciliumnetworkpolicy ledger -n mesh-bank -o yaml | grep -A 20 '^spec:'
```

### Good to know
- The authentication doesn't encrypt anything. Encryption is a separate setting of Cilium for the whole cluster, with WireGuard or IPsec.

## Question 38: Close what a machine does not need

Three small jobs, each with its own tool: `ss` for open ports, `find` for files with special rights, `chmod` to take rights away.

### Stop the program and delete its file
```bash
ss -ltnp 'sport = :7070'
PID=$(ss -Hltnp 'sport = :7070' | sed -n 's/.*pid=\([0-9]*\).*/\1/p')
FILE=$(tr '\0' '\n' < /proc/$PID/cmdline | tail -n 1)
echo "$FILE"
kill $PID
rm "$FILE"
```
`ss -ltnp` lists the listening TCP ports with the name and the number of the program, but without its path. The full command is in `/proc/<number>/cmdline`, and the path of the file is in there. `ps -fp $PID` shows it as well.

Read the path before you stop the program. Afterwards, the information is gone.

### Take away the special right
```bash
find /opt/practice/tools -perm /4000 -ls
chmod u-s $(find /opt/practice/tools -perm /4000)
```
The right is called SUID. You recognize it by the `s` in `-rwsr-xr-x`: the program runs as its owner, here root, no matter who starts it. `u-s` removes only this bit, so the program can still be used.

### Protect the file with the password
```bash
chmod 600 /opt/practice/etc/mail.conf
```

### Check your work
```bash
ss -ltn 'sport = :7070'
ls -l /opt/practice/lib /opt/practice/tools /opt/practice/etc
```
Nothing listens on `7070` any more. There are two files left in `lib`, all four tools have `-rwxr-xr-x`, and `mail.conf` has `-rw-------`.

### Good to know
- If the program is a service, stopping it isn't enough, it comes back with the next start. Use `systemctl disable --now <name>`.

## Question 39: Harden the settings of a container engine

Five requirements, but only three of the settings are in the file already. The names of the others are in the [Docker documentation](https://docs.docker.com/reference/cli/dockerd/).

### Correct the file
```bash
cat > /tmp/exam/engine/daemon.json <<'EOF'
{
  "data-root": "/var/lib/docker",
  "icc": false,
  "live-restore": true,
  "log-driver": "json-file",
  "log-opts": {
    "max-size": "10m",
    "max-file": "3"
  },
  "max-concurrent-downloads": 5,
  "no-new-privileges": true
}
EOF
```
- `icc` stands for "inter-container communication". Containers in the default network can't talk to each other any more.
- `insecure-registries` is gone. The value `0.0.0.0/0` allowed unencrypted connections to every registry in the world.
- `live-restore` keeps containers alive while Docker restarts.
- All values in `log-opts` are texts, so even the `3` needs quotes. Without them, Docker doesn't start.

### Check your work
```bash
dockerd --validate --config-file=/tmp/exam/engine/daemon.json
```
```output
configuration OK
```
In JSON, a missing or an extra comma is the most common mistake. This command finds it.

### Good to know
- On a real machine, the file is `/etc/docker/daemon.json`. The new settings count after `systemctl restart docker`.

## Question 40: Decide who gets a certificate

The names of the requests tell you nothing, so look inside. A signing request contains the user as `CN` and the groups as `O`. The question is which of these groups has all rights.

### Find the dangerous group
```bash
kubectl get clusterrolebindings -o wide | grep -E 'NAME|cluster-admin'
```
Besides the usual entries, the group `night-shift` has the role `cluster-admin`.

### Read the requests
```bash
for NAME in $(kubectl get csr -o jsonpath='{.items[*].metadata.name}'); do
  echo "$NAME $(kubectl get csr $NAME -o jsonpath='{.spec.request}' | base64 -d | openssl req -noout -subject)"
done | tee /tmp/exam/requests/list.txt
```
One line has two groups, and the second one is `night-shift`. The column `REQUESTOR` of `kubectl get csr` doesn't help here. It says who has sent the request, not who the certificate is for.

### Deny one, approve the others
```bash
kubectl certificate deny $(grep night-shift /tmp/exam/requests/list.txt | cut -d' ' -f1)
kubectl certificate approve $(grep -v night-shift /tmp/exam/requests/list.txt | grep access- | cut -d' ' -f1)
```
You can also type the names. Take your time with this step: a certificate that has been issued can't be taken back.

### Save the certificate of mia
```bash
MIA=$(grep mia /tmp/exam/requests/list.txt | cut -d' ' -f1)
kubectl wait csr $MIA --for=jsonpath='{.status.certificate}' --timeout=30s
kubectl get csr $MIA -o jsonpath='{.status.certificate}' | base64 -d > /tmp/exam/requests/mia.crt
```

### Check your work
```bash
kubectl get csr
openssl x509 -in /tmp/exam/requests/mia.crt -noout -subject
```
Two requests are `Approved,Issued`, one is `Denied`, and the certificate belongs to `mia`.

## Question 41: Forbid shells in production

For the API server, `kubectl exec` is an operation of its own: it is called `CONNECT` and goes to `pods/exec`. A ValidatingAdmissionPolicy can catch it. RBAC would be the other way, but it can't be tied to the label of a namespace.

### Create the policy
```bash
kubectl apply -f - <<'EOF'
apiVersion: admissionregistration.k8s.io/v1
kind: ValidatingAdmissionPolicy
metadata:
  name: no-shells
spec:
  failurePolicy: Fail
  matchConstraints:
    resourceRules:
    - apiGroups: [""]
      apiVersions: ["v1"]
      operations: ["CONNECT"]
      resources: ["pods/exec", "pods/attach"]
  validations:
  - expression: "false"
    message: Shells are not allowed in production
EOF
```
The expression has to be true for a request to pass. `"false"` never is, so everything that matches is refused. All the choosing happens in `resourceRules`. If you wrote `CREATE` instead of `CONNECT`, the policy would never apply.

### Create the binding
```bash
kubectl apply -f - <<'EOF'
apiVersion: admissionregistration.k8s.io/v1
kind: ValidatingAdmissionPolicyBinding
metadata:
  name: no-shells
spec:
  policyName: no-shells
  validationActions: ["Deny"]
  matchResources:
    namespaceSelector:
      matchLabels:
        stage: production
EOF
```

### Check your work
```bash
sleep 8
kubectl exec oven -n bakery-prod -- date || echo "refused"
kubectl exec oven -n bakery-test -- date
kubectl logs oven -n bakery-prod
```
The first command fails with your message, the other two work.

### Good to know
- `kubectl debug` is another way into a Pod. It uses `pods/ephemeralcontainers`, and this policy doesn't cover that.

## Question 42: Clean up before you enforce a standard

You don't have to check the Deployments by hand. Ask the API server what would happen: with `--dry-run=server`, it checks all running Pods against the standard and lists the violations, without changing anything.

### Let the API server search
```bash
kubectl label namespace legacy pod-security.kubernetes.io/enforce=baseline --dry-run=server
```
The warnings name two Pods:
- `exporter` mounts a folder of the node (`hostPath`). That it's only mounted read-only makes no difference.
- `tuner` has the capability `SYS_NICE`, which isn't on the list of allowed ones.

The others look suspicious, but `baseline` accepts them. Running as root, `NET_BIND_SERVICE` and `allowPrivilegeEscalation: true` are only forbidden in `restricted`.

### Delete the two and enforce the standard
```bash
kubectl delete deployment exporter tuner -n legacy
kubectl label namespace legacy pod-security.kubernetes.io/enforce=baseline
```
Keep this order. The label doesn't stop Pods that are running already. You wouldn't notice the violations until the Pods have to start again, perhaps weeks later.

### Check your work
```bash
kubectl get deployments -n legacy
kubectl run check --image=busybox:1.36 -n legacy --dry-run=server --overrides='{"spec":{"hostPID":true}}' || echo "refused"
```
`billing`, `proxy` and `wiki` are still running, and the Pod with `hostPID` is refused.

## Question 43: Give a container only the secret it needs

The container gets the Secret in two ways, so there are two things to repair: remove the variables, and limit the volume to a single key.

### Change the Deployment
```bash
kubectl patch deployment sender -n mailing --patch '
spec:
  template:
    spec:
      containers:
      - name: sender
        envFrom: null
      volumes:
      - name: smtp
        secret:
          secretName: smtp
          defaultMode: 0440
          items:
          - key: password
            path: password
'
```
- `envFrom: null` removes the whole block. Variables are the worse way for passwords anyway: every program that the container starts gets them too.
- As soon as there is an `items` list, only the keys in it become files. `path` is the name of the file.
- `0440` lets the owner and the group read. The file belongs to root, and the group comes from `fsGroup: 10001` in the Pod. That's how the user `10001` can read it. With `0400`, the application would lose its access.

### Check your work
```bash
kubectl rollout status deployment sender -n mailing --timeout=120s
kubectl exec deployment/sender -n mailing -- ls -lL /etc/smtp
kubectl exec deployment/sender -n mailing -- env | grep SMTP_ || echo "no variables"
kubectl logs deployment/sender -n mailing --tail=1
```
There is one file with `-r--r-----`, no variable, and the application reports `password found`.

### Good to know
- `kubectl patch` with JSON only knows decimal numbers. There, `0440` would be `288`.

## Question 44: Hide internal tools from the outside

The type of a Service decides who can reach it. `NodePort` and `LoadBalancer` open a port on the nodes, `ClusterIP` only works inside the cluster. So changing the type is all you need.

### Change the two Services
```bash
kubectl get services -n office-tools
kubectl patch service dashboard -n office-tools -p '{"spec":{"type":"ClusterIP"}}'
kubectl patch service queue-admin -n office-tools -p '{"spec":{"type":"ClusterIP"}}'
```
The name, the port and the cluster IP stay the same, so nobody inside the cluster notices. Kubernetes removes the node ports by itself. If you deleted the Services and created them again, they would get new addresses, and there would be a gap.

### Check your work
```bash
kubectl get services -n office-tools
kubectl exec client -n office-tools -- wget -T 2 -qO- http://dashboard:3000 | grep title
kubectl exec client -n office-tools -- wget -T 2 -qO- http://queue-admin:15672 | grep title
```
Both are `ClusterIP`, and the column `PORT(S)` only shows one number for them, for example `3000/TCP`. They still answer.

### Good to know
- An administrator who needs the dashboard uses `kubectl port-forward service/dashboard 3000 -n office-tools`. This opens a connection for one person, and only as long as the command runs.

## Question 45: Issue a certificate for several names

The CA signs, and it also decides what is in the certificate. So the names, the purpose and the limits go into a small file that you use for signing.

### Write down the properties
```bash
cd /tmp/exam/ca
cat > registry.ext <<'EOF'
basicConstraints = critical, CA:FALSE
keyUsage = critical, digitalSignature, keyEncipherment
extendedKeyUsage = serverAuth
subjectAltName = DNS:registry.internal, DNS:registry.office.svc, IP:10.20.30.40
EOF
```
- `CA:FALSE` means that nobody can sign other certificates with it.
- `serverAuth` is the "only for a server".
- Names begin with `DNS:`, the address with `IP:`. An address after `DNS:` isn't accepted by clients.

### Create the key and sign the certificate
```bash
openssl req -new -newkey rsa:2048 -nodes -keyout registry.key -out registry.csr -subj /CN=registry.internal
openssl x509 -req -in registry.csr -CA ca.crt -CAkey ca.key -CAcreateserial -days 90 -extfile registry.ext -out registry.crt
```
The first command creates the key and a signing request, the second one signs it with the CA. Don't forget `-extfile`. Without it, you get a certificate without any alternative names.

### Store both in the cluster
```bash
kubectl create secret tls registry-tls --cert=registry.crt --key=registry.key -n office
```

### Check your work
```bash
openssl verify -CAfile ca.crt -verify_hostname registry.office.svc registry.crt
openssl x509 -in registry.crt -noout -dates -ext subjectAltName,extendedKeyUsage,basicConstraints
kubectl get secret registry-tls -n office
```
`verify` says `OK`. Below that you see the 90 days, the two names, the address and `TLS Web Server Authentication`.

## Question 46: Sort out a folder full of certificates

The files have useless names, but certificates can speak for themselves. Three questions, three commands: who is it for (`-subject`), who has signed it (`openssl verify`), and which key fits (compare the public keys).

### Read the certificates
```bash
cd /tmp/exam/found
for FILE in cert-*.crt; do
  echo "$FILE $(openssl x509 -in $FILE -noout -subject) $(openssl verify -CAfile ca.crt $FILE 2>&1 | tail -n 1)"
done
```
- You are looking for `O = system:masters`. Don't be fooled by `CN = admin`. That is only a name, and the group decides about the rights.
- One certificate doesn't get an `OK`. It comes from another CA.

### Save both names
```bash
for FILE in cert-*.crt; do
  openssl x509 -in $FILE -noout -subject | grep -q system:masters && echo $FILE > /tmp/exam/answers/admin.txt
  openssl verify -CAfile ca.crt $FILE > /dev/null 2>&1 || echo $FILE > /tmp/exam/answers/foreign.txt
done
```
Looking at the issuer isn't enough here. The other CA has the same name as yours, `kubernetes`. Only `openssl verify` really checks the signature.

### Find the key
A certificate contains the public half of its key. Calculate the same half from each private key, and compare:
```bash
ADMIN=$(cat /tmp/exam/answers/admin.txt)
for KEY in key-*.key; do
  [ "$(openssl pkey -in $KEY -pubout)" = "$(openssl x509 -in $ADMIN -noout -pubkey)" ] && echo $KEY > /tmp/exam/answers/key.txt
done
```

### Check your work
```bash
head /tmp/exam/answers/*.txt
openssl x509 -in $ADMIN -noout -subject
```
There are three answers, and the subject contains `system:masters`.

### Good to know
- Kubernetes can't revoke a client certificate, and the rights of `system:masters` can't be taken away with RBAC either. If such a key gets into the wrong hands, the CA of the cluster has to be replaced.

## Question 47: Find containers without a syscall filter

The profile can be set for the Pod and for each container, and the container wins. So a good setting on the Pod proves nothing as long as you haven't looked at every container. And if there is no setting at all, there is no filter.

### Compare the settings
```bash
for NAME in lathe drill press; do
  echo "== $NAME"
  kubectl get deployment $NAME -n workshop -o jsonpath='{"Pod: "}{.spec.template.spec.securityContext.seccompProfile.type}{"\n"}{range .spec.template.spec.containers[*]}{.name}{": "}{.securityContext.seccompProfile.type}{"\n"}{end}'
done
```
```output
== lathe
Pod: RuntimeDefault
lathe: 
gauge: Unconfined
== drill
Pod: 
drill: RuntimeDefault
cooler: 
== press
Pod: Unconfined
press: 
```
Three containers have no filter:
- `gauge` in `lathe` switches it off for itself.
- `cooler` in `drill` has no setting, and its Pod hasn't either.
- `press` gets `Unconfined` from its Pod.

### Correct the three places
```bash
kubectl patch deployment lathe -n workshop --patch '
spec:
  template:
    spec:
      containers:
      - name: gauge
        securityContext:
          seccompProfile:
            type: RuntimeDefault
'
for NAME in drill press; do
kubectl patch deployment $NAME -n workshop --patch '
spec:
  template:
    spec:
      securityContext:
        seccompProfile:
          type: RuntimeDefault
'
done
```
For `drill` and `press`, the setting goes to the Pod. Then it also covers containers that somebody adds later.

### Check your work
Ask the kernel instead of the YAML. `Seccomp: 2` means that a filter is active, `0` means none:
```bash
for NAME in lathe drill press; do kubectl rollout status deployment $NAME -n workshop --timeout=120s; done
kubectl exec deployment/lathe -n workshop -c gauge -- grep Seccomp: /proc/self/status
kubectl exec deployment/drill -n workshop -c cooler -- grep Seccomp: /proc/self/status
kubectl exec deployment/press -n workshop -c press -- grep Seccomp: /proc/self/status
```
You see a `2` three times.

## Question 48: Let several groups in with one rule

`matchLabels` can only say "this label has this value". For "one of these values" and "this label must not exist", you need `matchExpressions`.

### Create the policy
```bash
kubectl apply -f - <<'EOF'
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: ledger-access
  namespace: billing
spec:
  podSelector:
    matchLabels:
      app: ledger
  policyTypes:
  - Ingress
  ingress:
  - from:
    - podSelector:
        matchExpressions:
        - key: role
          operator: In
          values: ["api", "worker"]
        - key: suspended
          operator: DoesNotExist
    ports:
    - protocol: TCP
      port: 8080
EOF
```
- The two expressions belong to one selector, so both have to be true.
- `In` accepts any of the values. A new role is just one more word in this list.
- `DoesNotExist` has no `values`. It only asks whether the label is there, and the value doesn't matter.

If you made two entries below `from` instead, one of them would be enough. `old-worker` would get in because of its role, even though it is suspended.

### Check your work
```bash
sleep 5
for POD in api worker website old-worker; do
  echo "$POD: $(kubectl exec $POD -n billing -- wget -qO- -T 2 http://ledger:8080 2>&1 | head -n 1)"
done
```
`api` and `worker` get the answer `invoices`. For `website` and `old-worker`, the download times out.
