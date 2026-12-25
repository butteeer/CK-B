# CKS Practice Questions - Solutions

## Question 1: Write an audit policy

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

On a kubeadm cluster, the API server reads the file through `--audit-policy-file` and writes to `--audit-log-path`. Both files have to be mounted into its static Pod.

## Question 2: Let Pods talk to one namespace only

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
sleep 5
kubectl exec client -n shopfront -- wget -q -T 5 -O /dev/null http://web.orders && echo allowed
```

## Question 3: Run untrusted code in a sandbox

```bash
kubectl apply -f - <<'EOF'
apiVersion: node.k8s.io/v1
kind: RuntimeClass
metadata:
  name: gvisor
handler: runsc
EOF
kubectl patch deployment untrusted -n sandbox -p '{"spec":{"template":{"spec":{"runtimeClassName":"gvisor"}}}}'
```

On a node with gVisor, `dmesg` in the container would show the messages of the gVisor kernel.

## Question 4: Make a Deployment meet the restricted standard

The events name everything that is missing:

```bash
kubectl get events -n vault | grep -i forbidden
```

```bash
kubectl patch deployment signer -n vault -p '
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
kubectl rollout status deployment signer -n vault --timeout=60s
```

## Question 5: Give a Pod a token that expires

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
kubectl wait pod caller -n tokens --for=condition=Ready --timeout=60s
```

The kubelet replaces the token before it expires, so the application should read the file again from time to time.

## Question 6: Find the account with too much power

List who is bound to `cluster-admin`:

```bash
kubectl get clusterrolebindings -o json | jq -r '.items[] | select(.roleRef.name == "cluster-admin") | "\(.metadata.name): \(.subjects[0].kind) \(.subjects[0].name)"'
```

The harmless name `nightly-report` hides the binding of the account `reporter`.

```bash
echo reporter > /tmp/exam/admin/account.txt
kubectl delete clusterrolebinding nightly-report
kubectl create rolebinding dev-view -n dev --clusterrole=view --serviceaccount=dev:reporter
```

A RoleBinding to a ClusterRole only gives access in its own namespace.

## Question 7: Make a web server read-only

```bash
kubectl patch deployment pages -n static -p '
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
kubectl rollout status deployment pages -n static --timeout=60s
```

## Question 8: Only allow images from your registry

The rule is written in CEL, the Common Expression Language.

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
---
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
sleep 5
```

The slash at the end matters. Without it, `registry.k8s.io.evil.example` would be accepted as well.

## Question 9: Pin an image to its digest

The status of the Pod shows which image is running:

```bash
digest=$(kubectl get pods -n pinned -l app=gateway -o jsonpath='{.items[0].status.containerStatuses[0].imageID}' | sed 's/.*@//')
kubectl set image deployment gateway -n pinned nginx=nginx@$digest
kubectl rollout status deployment gateway -n pinned --timeout=60s
```

## Question 10: Take a password out of a Deployment

```bash
kubectl create secret generic smtp -n mailer --from-literal=password=tidal-otter-91
kubectl patch deployment mailer -n mailer -p '
spec:
  template:
    spec:
      containers:
        - name: mailer
          env: null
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
kubectl rollout status deployment mailer -n mailer --timeout=60s
```

The old password was visible to others, so in real life it should also be replaced.

## Question 11: Allow access to a single Secret

`--resource-name` limits a rule to objects with this name:

```bash
kubectl create role web-tls-reader -n apps --verb=get --resource=secrets --resource-name=web-tls
kubectl create rolebinding web-tls-reader -n apps --role=web-tls-reader --serviceaccount=apps:web
```

Do not add `list`: its answer contains the content of the Secrets.

## Question 12: Replace a certificate that is about to expire

```bash
cd /tmp/exam/tls
openssl req -x509 -newkey rsa:2048 -nodes -days 365 -keyout tls.key -out tls.crt -subj /CN=checkout.example -addext subjectAltName=DNS:checkout.example
kubectl create secret tls checkout-tls -n checkout-tls --cert=tls.crt --key=tls.key --dry-run=client -o yaml | kubectl apply -f -
```

Check when it expires:

```bash
kubectl get secret checkout-tls -n checkout-tls -o jsonpath='{.data.tls\.crt}' | base64 -d | openssl x509 -noout -enddate
```

## Question 13: Take rights away from users who are not signed in

Users who are not signed in belong to the group `system:unauthenticated`:

```bash
kubectl get clusterrolebindings -o json | jq -r '.items[] | select(any(.subjects[]?; .name == "system:unauthenticated" or .name == "system:anonymous")) | "\(.metadata.name) -> \(.roleRef.name)"'
kubectl describe clusterrole status-page
kubectl delete clusterrolebinding status-page
```

## Question 14: Harden the settings of an API server

```bash
cd /tmp/exam/apiserver
sed -i 's/--anonymous-auth=true/--anonymous-auth=false/
s/--authorization-mode=AlwaysAllow/--authorization-mode=Node,RBAC/
s/--enable-admission-plugins=PodSecurity,LimitRanger/--enable-admission-plugins=PodSecurity,LimitRanger,NodeRestriction/
s/^\( *\)- --secure-port=6443/&\n\1- --profiling=false\n\1- --tls-min-version=VersionTLS12/' kube-apiserver.yaml
grep -- '- --' kube-apiserver.yaml
```

Profiling is on unless you turn it off, so a missing setting can also be a problem. If you make a mistake in the real file, the API server does not come back. Then look at `/var/log/pods` or use `crictl logs` on the node.

## Question 15: Harden the settings of a kubelet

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

`authentication.webhook` is about tokens, and `authorization.mode: Webhook` is about rights. The kubelet needs both.

## Question 16: Work through a CIS benchmark report

```bash
cd /tmp/exam/cis/node
grep FAIL ../report.txt
chmod 600 etc/kubernetes/manifests/etcd.yaml etc/kubernetes/admin.conf var/lib/kubelet/config.yaml
cd etc/kubernetes/manifests
sed -i 's/--client-cert-auth=false/--client-cert-auth=true/; s/--auto-tls=true/--auto-tls=false/' etcd.yaml
sed -i 's/^\( *\)- --bind-address=0.0.0.0/\1- --bind-address=127.0.0.1\n\1- --profiling=false/' kube-controller-manager.yaml
sed -i 's/--profiling=true/--profiling=false/' kube-scheduler.yaml
grep -- '- --' *.yaml
```

The line `[FAIL] 1.3.2` is about a setting that is missing in the file, so it has to be added.

## Question 17: Change the key that encrypts Secrets

The first provider and its first key are used for writing. All others are only tried for reading. `identity` means plain text, so it belongs at the end:

```bash
cd /tmp/exam/encryption
old=$(grep -A1 key-2025 config.yaml | awk '/secret/ {print $2}')
new=$(head -c 32 /dev/urandom | base64)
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
              secret: $new
            - name: key-2025
              secret: $old
      - identity: {}
EOF
```

After the restart of a real API server, you would write all Secrets again, so that they get the new key: `kubectl get secrets -A -o json | kubectl replace -f -`. Then you can remove the old key.

## Question 18: Let a service decide which images may run

```bash
cd /tmp/exam/image-policy
kubectl config set-cluster image-check --server=https://images.guard.example:8443/check --kubeconfig=backend.yaml
sed -i 's#kubeConfigFile: ""#kubeConfigFile: /etc/kubernetes/image-policy/backend.yaml#; s/defaultAllow: true/defaultAllow: false/' admission.yaml
sed -i 's#^\( *\)- --enable-admission-plugins=NodeRestriction#\1- --enable-admission-plugins=NodeRestriction,ImagePolicyWebhook\n\1- --admission-control-config-file=/etc/kubernetes/image-policy/admission.yaml#
s#^      volumeMounts:#&\n        - name: image-policy\n          mountPath: /etc/kubernetes/image-policy\n          readOnly: true#
s#^  volumes:#&\n    - name: image-policy\n      hostPath:\n        path: /etc/kubernetes/image-policy\n        type: Directory#' kube-apiserver.yaml
cat kube-apiserver.yaml
```

With `defaultAllow: true`, an attacker would only have to make the service unreachable to run any image.

## Question 19: Set Pod security rules for a whole cluster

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

The API server gets this file with `--admission-control-config-file`. The labels of a namespace still win over these defaults.

## Question 20: Follow an attacker through the audit log

Which addresses are not from the company?

```bash
cd /tmp/exam/audit-log
jq -r '.sourceIPs[0]' audit.log | grep -v '^10\.' | sort | uniq -c
ip=$(jq -r '.sourceIPs[0]' audit.log | grep -v '^10\.' | sort -u)
echo "$ip" > ip.txt
```

What did this address do, and with which result? The code `200` means that it worked, `403` that it was refused:

```bash
jq -r --arg ip "$ip" 'select(.sourceIPs[0] == $ip) | "\(.requestReceivedTimestamp) \(.user.username) \(.verb) \(.objectRef.resource) \(.objectRef.namespace)/\(.objectRef.name) \(.responseStatus.code)"' audit.log
jq -r --arg ip "$ip" 'select(.sourceIPs[0] == $ip and .verb == "get" and .objectRef.resource == "secrets" and .responseStatus.code == 200) | "\(.objectRef.namespace)/\(.objectRef.name)"' audit.log > secret.txt
```

The binding with the code `201` was created. The other one already existed:

```bash
name=$(jq -r --arg ip "$ip" 'select(.sourceIPs[0] == $ip and .objectRef.resource == "clusterrolebindings" and .responseStatus.code == 201) | .objectRef.name' audit.log)
kubectl describe clusterrolebinding "$name"
kubectl delete clusterrolebinding "$name"
```

In a real case, you would also change the stolen Secret and make the token of the ServiceAccount `ci-runner` invalid.

## Question 21: Stop the workload behind a Falco alert

```bash
cd /tmp/exam/falco
jq -c 'select(.output_fields["fd.name"] == "/etc/shadow")' alerts.json
jq -r 'select(.output_fields["fd.name"] == "/etc/shadow") | .rule' alerts.json > rule.txt
pod=$(jq -r 'select(.output_fields["fd.name"] == "/etc/shadow") | .output_fields["k8s.pod.name"]' alerts.json)
```

A Pod of a Deployment is named after its ReplicaSet, which is named after the Deployment:

```bash
kubectl get pod "$pod" -n thumbnails --show-labels
kubectl scale deployment "${pod%-*-*}" -n thumbnails --replicas=0
```

## Question 22: Write a Falco rule

```bash
cat >> /tmp/exam/falco/rules.yaml <<'EOF'

- list: package_managers
  items: [apk, apt, apt-get, dnf, yum]

- rule: Package manager in container
  desc: Somebody installs software in a running container
  condition: spawned_process and container and proc.name in (package_managers)
  output: Package manager started (pod=%k8s.pod.name namespace=%k8s.ns.name command=%proc.cmdline)
  priority: WARNING
EOF
docker run --rm -v /tmp/exam/falco:/rules --entrypoint falco falcosecurity/falco:0.41.3 -V /rules/rules.yaml
```

On a node with Falco, your own rules belong in `/etc/falco/falco_rules.local.yaml`. Falco loads them after the standard rules.

## Question 23: Isolate a compromised Pod

Compare the processes of the three Pods:

```bash
for pod in $(kubectl get pods -n portal -l app=portal -o name); do echo "$pod"; kubectl exec -n portal $pod -- ps | grep -vE 'nginx|ps$|PID'; done
for pod in $(kubectl get pods -n portal -l app=portal -o name); do kubectl exec -n portal $pod -- ps | grep -q '[k]workerd' && bad=$pod; done
```

Cut the connections first. Then remove the label `app`, which both the Deployment and the Service use to find their Pods:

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
  policyTypes: ["Ingress", "Egress"]
EOF
kubectl label $bad -n portal quarantine=true app-
kubectl rollout status deployment portal -n portal --timeout=60s
kubectl get pods -n portal --show-labels
```

## Question 24: Use your own seccomp profile

The path in the Pod starts at the seccomp folder of the kubelet, `/var/lib/kubelet/seccomp`:

```bash
kubectl patch deployment converter -n converter -p '{"spec":{"template":{"spec":{"containers":[{"name":"converter","securityContext":{"seccompProfile":{"type":"Localhost","localhostProfile":"profiles/converter.json"}}}]}}}}'
kubectl rollout status deployment converter -n converter --timeout=60s
sleep 2
kubectl logs deployment/converter -n converter --tail=2
```

## Question 25: Prepare an AppArmor profile for a Pod

In AppArmor, a `deny` rule always wins over a rule that allows something:

```bash
cat > /tmp/exam/apparmor/scanner-readonly <<'EOF'
#include <tunables/global>

profile scanner-readonly flags=(attach_disconnected) {
  #include <abstractions/base>

  # All files may be used
  file,

  # Nothing may be written
  deny /** w,
}
EOF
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
kubectl apply --dry-run=server -f /tmp/exam/apparmor/pod.yaml
```

On a node with AppArmor, `apparmor_parser -q <file>` loads the profile, and `aa-status` lists it. The name in the Pod is the name of the profile, not of the file.

## Question 26: Take away the access to the node

With a patch, `null` removes a field:

```bash
kubectl patch deployment inventory -n agents --type=merge --patch-file /dev/stdin <<'EOF'
spec:
  template:
    spec:
      hostNetwork: null
      hostPID: null
      hostIPC: null
      volumes: null
      containers:
        - name: inventory
          image: busybox:1.36
          command: ["sh", "-c", "while true; do echo \"list sent\"; sleep 3600; done"]
          securityContext:
            runAsUser: 10001
            allowPrivilegeEscalation: false
            capabilities:
              drop: ["ALL"]
EOF
kubectl rollout status deployment inventory -n agents --timeout=60s
kubectl exec deployment/inventory -n agents -- id
```

## Question 27: Replace a token that never expires

```bash
kubectl get secrets -n deploy-bot
kubectl describe secret deployer-login -n deploy-bot | grep -E '^(Type|Annotations)'
```

A token from such a Secret is valid as long as the Secret exists. So delete the Secret. Tokens from `kubectl create token` expire by themselves:

```bash
kubectl delete secret deployer-login -n deploy-bot
kubectl create token deployer -n deploy-bot --duration=1h > /tmp/exam/tokens/deployer.txt
kubectl patch serviceaccount default -n deploy-bot -p '{"automountServiceAccountToken":false}'
```

## Question 28: Take away rights that lead to more rights

The ClusterRole has an `aggregationRule`. Its rules come from all ClusterRoles with a certain label:

```bash
kubectl get clusterrole helpdesk -o yaml
kubectl get clusterroles -l company.example/part-of=helpdesk -o yaml | grep -E 'name:|verbs|^    - |resources'
```

- With `impersonate`, a member can act as any user, for example as an administrator.
- With `create` on `serviceaccounts/token`, a member gets the rights of any ServiceAccount.
- With `bind` and `escalate`, somebody can give away rights that they do not have themselves.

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
sleep 2
kubectl auth can-i --list --as=dora --as-group=helpdesk
```

## Question 29: Separate two teams in one cluster

As soon as a quota limits CPU and memory, a Pod without requests is refused. That is why the LimitRange belongs to it.

```bash
for team in team-red team-blue; do
kubectl label namespace $team pod-security.kubernetes.io/enforce=baseline
kubectl apply -n $team -f - <<'EOF'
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
  policyTypes: ["Ingress"]
  ingress:
    - from:
        - podSelector: {}
EOF
done
sleep 2
kubectl exec client -n team-red -- wget -T 2 -qO- http://web.team-blue || echo "blocked"
```

In a NetworkPolicy, a `podSelector` without a `namespaceSelector` only means Pods in the same namespace.

## Question 30: Only deploy what the publisher has signed

```bash
cd /tmp/exam/release
for file in notes-*.yaml; do
  echo "$file: $(openssl dgst -sha256 -verify publisher.pub -signature $file.sig $file 2>&1 | head -1)"
done
```

`Verified OK` means that the file was signed with the private key of the publisher and has not been changed since:

```bash
rm -f rejected.txt
for file in notes-*.yaml; do
  if openssl dgst -sha256 -verify publisher.pub -signature $file.sig $file > /dev/null 2>&1; then kubectl apply -f $file; else echo $file >> rejected.txt; fi
done
cat rejected.txt
kubectl rollout status deployment notes -n release --timeout=60s
```

For container images, the tool `cosign` does the same: `cosign verify --key publisher.pub <image>`.

## Question 31: Find an image with a vulnerable library

```bash
cd /tmp/exam/sbom
kubectl get deployments -n catalog -o wide
for name in covers prices search; do
  image=$(kubectl get deployment $name -n catalog -o jsonpath='{.spec.template.spec.containers[0].image}')
  docker run --rm anchore/syft:v1.32.0 -q registry:$image -o spdx-json > $name.json
  echo "$name: $(jq '[.packages[] | select(.name == "libxml2")] | length' $name.json)"
done
```

Search the lists for the library:

```bash
name=$(grep -l '"libxml2"' covers.json prices.json search.json | cut -d. -f1)
mv $name.json affected.json
jq -r 'first(.packages[] | select(.name == "libxml2") | .versionInfo)' affected.json > version.txt
kubectl scale deployment $name -n catalog --replicas=0
```

If you keep the SBOMs of all your images, you can answer such a question in seconds.

## Question 32: Update the images with a known hole

```bash
kubectl get deployments -n storefront -o wide
for name in cart checkout reviews; do
  image=$(kubectl get deployment $name -n storefront -o jsonpath='{.spec.template.spec.containers[0].image}')
  if docker run --rm -v trivy:/root/.cache aquasec/trivy:0.67.2 image -q --scanners vuln --severity CRITICAL "$image" | grep -q CVE-2021-3711; then
    echo $name | tee -a /tmp/exam/trivy/affected.txt
  fi
done
```

```bash
for name in $(cat /tmp/exam/trivy/affected.txt); do
  kubectl set image deployment $name -n storefront nginx=nginx:1.27-alpine
  kubectl rollout status deployment $name -n storefront --timeout=60s
done
```

The volume `trivy` keeps the database, so only the first scan has to download it.

The version number alone is not enough: `1.20.1` is older than `1.21.0`, but its image was built again after the hole in OpenSSL had been closed.

## Question 33: Correct a manifest with KubeLinter

```bash
docker run --rm -v /tmp/exam/lint:/lint stackrox/kube-linter:v0.8.3 lint /lint/feedback.yaml || true
```

Each finding names the check, explains it, and says what to do. The selector of the Service has a typo, too: it fits no Pod.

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
docker run --rm -v /tmp/exam/lint:/lint stackrox/kube-linter:v0.8.3 lint /lint/feedback.yaml
kubectl apply -f /tmp/exam/lint/feedback.yaml
kubectl rollout status deployment feedback -n feedback --timeout=60s
```

## Question 34: Judge manifests with Kubesec

```bash
cd /tmp/exam/kubesec
for file in api.yaml mail.yaml worker.yaml; do
  score=$(docker run --rm -i kubesec/kubesec:v2 scan /dev/stdin < $file | jq '.[0].score')
  echo "$file: $score"
  [ "$score" -lt 0 ] && echo $file > critical.txt
done
file=$(cat critical.txt)
docker run --rm -i kubesec/kubesec:v2 scan /dev/stdin < $file | jq '.[0].scoring.critical'
```

The Pod sees all processes of the node, and with `SYS_ADMIN`, the container is almost as powerful as a privileged one. Remove both:

```bash
sed -i '/hostPID/d; /capabilities:/d; /SYS_ADMIN/d' $file
docker run --rm -i kubesec/kubesec:v2 scan /dev/stdin < $file > report.json
jq '.[0].score' report.json
```

## Question 35: Build an image without secrets

`docker history --no-trunc` shows every variable that was set during the build. A file that is deleted in a later step is still in the earlier layer. So the key must never get into the build:

```bash
cat > /tmp/exam/build/Dockerfile <<'EOF'
FROM busybox:1.36
WORKDIR /app
COPY server.sh ./
COPY public ./public
USER 10001
EXPOSE 8080
CMD ["sh", "/app/server.sh"]
EOF
docker build -t status-page:2.0 /tmp/exam/build
docker history --no-trunc status-page:2.0
docker run --rm --entrypoint find status-page:2.0 /app
```

A file `.dockerignore` with the lines `.env` and `notes.txt` is additional protection. In a cluster, the key would come from a Secret. This key has already been in an image, so it should also be replaced.

## Question 36: Only allow encrypted connections with Istio

`STRICT` only accepts mutual TLS, `PERMISSIVE` accepts both:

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
kubectl get peerauthentications -n mesh-shop
```

For the whole mesh, you would create the object `default` in the namespace of Istio itself, `istio-system`.

## Question 37: Let Pods prove who they are with Cilium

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
        mode: "required"
EOF
kubectl get ciliumnetworkpolicies -n mesh-bank
```

This makes sure that both sides are who they say they are. The encryption is a separate setting of Cilium for the whole cluster, with WireGuard or IPsec.

## Question 38: Close what a machine does not need

`ss` shows which process uses a port, and `/proc` shows how it was started:

```bash
ss -ltnp 'sport = :7070'
pid=$(ss -Hltnp 'sport = :7070' | sed -n 's/.*pid=\([0-9]*\).*/\1/p')
file=$(tr '\0' '\n' < /proc/$pid/cmdline | tail -1)
echo "$file"
kill $pid
rm "$file"
```

A file with the SUID bit runs as its owner. `find` can search for it:

```bash
find /opt/practice -perm /6000 -ls
chmod u-s $(find /opt/practice/tools -perm /4000)
chmod 600 /opt/practice/etc/mail.conf
ls -l /opt/practice/tools /opt/practice/etc
```

If a program is a service of systemd, also use `systemctl disable --now <name>`. Otherwise, it comes back after the next start of the machine.

## Question 39: Harden the settings of a container engine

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
dockerd --validate --config-file=/tmp/exam/engine/daemon.json
```

The values in `log-opts` are always text, so the `3` needs quotation marks. On a real machine, the file is `/etc/docker/daemon.json`, followed by `systemctl restart docker`.

## Question 40: Decide who gets a certificate

Which groups have all rights?

```bash
kubectl get clusterrolebindings -o json | jq -r '.items[] | select(.roleRef.name == "cluster-admin") | "\(.metadata.name): \([.subjects[]? | "\(.kind) \(.name)"] | join(", "))"'
```

The request inside of the object is encoded with base64. In its subject, `CN` is the user and every `O` is a group:

```bash
for name in $(kubectl get csr -o jsonpath='{.items[*].metadata.name}'); do
  subject=$(kubectl get csr $name -o jsonpath='{.spec.request}' | base64 -d | openssl req -noout -subject)
  echo "$name $subject"
  case $subject in
    *night-shift*) kubectl certificate deny $name;;
    *) kubectl certificate approve $name;;
  esac
  case $subject in *"mia"*) mia=$name;; esac
done
sleep 2
kubectl get csr $mia -o jsonpath='{.status.certificate}' | base64 -d > /tmp/exam/requests/mia.crt
openssl x509 -in /tmp/exam/requests/mia.crt -noout -subject -enddate
```

## Question 41: Forbid shells in production

`kubectl exec` is a request of the type `CONNECT` to `pods/exec`. The policy says what is refused, and the binding says where:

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
---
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
sleep 5
kubectl exec oven -n bakery-prod -- date || true
kubectl exec oven -n bakery-test -- date
```

## Question 42: Clean up before you enforce a standard

With `--dry-run=server`, nothing is changed, but the API server already checks the running Pods and lists all violations:

```bash
kubectl label namespace legacy pod-security.kubernetes.io/enforce=baseline --dry-run=server
```

`exporter` uses a folder of the node, and `tuner` has the capability `SYS_NICE`. The user root and the capability `NET_BIND_SERVICE` are allowed in `baseline`, but not in `restricted`.

```bash
kubectl delete deployment exporter tuner -n legacy
kubectl label namespace legacy pod-security.kubernetes.io/enforce=baseline
kubectl get deployments -n legacy
```

## Question 43: Give a container only the secret it needs

`items` selects single keys of a Secret, and `defaultMode` sets the rights of the files:

```bash
kubectl patch deployment sender -n mailing --type=json -p '[
  {"op": "remove", "path": "/spec/template/spec/containers/0/envFrom"},
  {"op": "replace", "path": "/spec/template/spec/volumes/0/secret",
   "value": {"secretName": "smtp", "defaultMode": 288, "items": [{"key": "password", "path": "password"}]}}
]'
kubectl rollout status deployment sender -n mailing --timeout=60s
kubectl exec deployment/sender -n mailing -- ls -lL /etc/smtp
```

JSON only knows decimal numbers, and `288` is the same as `0440`. In YAML, you can write `defaultMode: 0440`.

## Question 44: Hide internal tools from the outside

```bash
kubectl get services -n office-tools
for name in dashboard queue-admin; do kubectl patch service $name -n office-tools -p '{"spec":{"type":"ClusterIP"}}'; done
kubectl get services -n office-tools
```

If an administrator needs one of these tools on their own computer, `kubectl port-forward service/dashboard -n office-tools 3000` opens a temporary connection that only they can use.

## Question 45: Issue a certificate for several names

The names and the purpose belong into a file with extensions, which is used for signing:

```bash
cd /tmp/exam/ca
cat > registry.ext <<'EOF'
basicConstraints = critical, CA:FALSE
keyUsage = critical, digitalSignature, keyEncipherment
extendedKeyUsage = serverAuth
subjectAltName = DNS:registry.internal, DNS:registry.office.svc, IP:10.20.30.40
EOF

openssl req -new -newkey rsa:2048 -nodes -keyout registry.key -out registry.csr -subj /CN=registry.internal
openssl x509 -req -in registry.csr -CA ca.crt -CAkey ca.key -CAcreateserial -days 90 -extfile registry.ext -out registry.crt

openssl verify -CAfile ca.crt -verify_hostname registry.office.svc registry.crt
openssl x509 -in registry.crt -noout -text
kubectl create secret tls registry-tls -n office --cert=registry.crt --key=registry.key
```

`openssl x509 -req` does not take over the names from the signing request by itself. Without `-extfile`, they would be missing in the certificate.

## Question 46: Sort out a folder full of certificates

Show the subject of each certificate, and check whether the CA has signed it:

```bash
cd /tmp/exam/found
for file in cert-*.crt; do
  openssl x509 -in $file -noout -subject
  openssl verify -CAfile ca.crt $file
done
```

A certificate and a key belong together if they contain the same public key:

```bash
admin=$(for file in cert-*.crt; do openssl x509 -in $file -noout -subject | grep -q system:masters && echo $file; done)
echo $admin > /tmp/exam/answers/admin.txt

for key in key-*.key; do
  [ "$(openssl pkey -in $key -pubout)" = "$(openssl x509 -in $admin -noout -pubkey)" ] && echo $key > /tmp/exam/answers/key.txt
done

for file in cert-*.crt; do
  openssl verify -CAfile ca.crt $file > /dev/null 2>&1 || echo $file > /tmp/exam/answers/foreign.txt
done
head /tmp/exam/answers/*
```

The other CA has the same name as yours, so comparing the `issuer` is not enough. Only `openssl verify` checks the signature.

Kubernetes cannot revoke a client certificate. If somebody else may have the key of an administrator, the CA of the cluster has to be replaced.

## Question 47: Find containers without a syscall filter

Look at the settings of the Pods and of their containers. A setting of a container has priority over the one of its Pod, and without any setting the container runs without a filter:

```bash
kubectl get deployments -n workshop -o json | jq -r '.items[] | .metadata.name as $d
  | .spec.template.spec | .securityContext.seccompProfile.type as $pod
  | .containers[] | "\($d) \(.name): container=\(.securityContext.seccompProfile.type) pod=\($pod)"'
```

- `lathe`: the container `gauge` switches the filter off again.
- `drill`: `cooler` has no setting at all.
- `press`: the filter is switched off for the whole Pod.

The simplest solution is to set the profile for each Pod and to remove the exception in `gauge`:

```bash
for name in drill press lathe; do
  kubectl patch deployment $name -n workshop -p '{"spec":{"template":{"spec":{"securityContext":{"seccompProfile":{"type":"RuntimeDefault"}}}}}}'
done
kubectl patch deployment lathe -n workshop --type=json -p '[{"op": "remove", "path": "/spec/template/spec/containers/1/securityContext"}]'
for name in lathe drill press; do kubectl rollout status deployment $name -n workshop --timeout=60s; done
kubectl exec deployment/lathe -n workshop -c gauge -- grep Seccomp: /proc/self/status
```

`Seccomp: 2` means that the filter is active, and `0` that there is none.

## Question 48: Let several groups in with one rule

`matchExpressions` can list several values, and can also demand that a label does not exist. All conditions in one selector have to be true:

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
  policyTypes: [Ingress]
  ingress:
    - from:
        - podSelector:
            matchExpressions:
              - {key: role, operator: In, values: [api, worker]}
              - {key: suspended, operator: DoesNotExist}
      ports:
        - {protocol: TCP, port: 8080}
EOF
sleep 3
for pod in api worker website old-worker; do echo "$pod: $(kubectl exec $pod -n billing -- wget -qO- -T 2 http://ledger:8080 2>&1)"; done
```

Two separate entries below `from` would mean "or". Then `old-worker` would still get in because of its role.
