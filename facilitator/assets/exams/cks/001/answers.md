# CKS Practice Lab - Kubernetes Security Essentials

## Question 1: Network Policies for Backend Services

One policy can control both directions of the same Pods. Incoming traffic goes under `ingress` with `from`, outgoing traffic under `egress` with `to`. As soon as a direction is listed in `policyTypes`, everything you don't allow in it is blocked.

### Create the policy
```bash
kubectl apply -f - <<'EOF'
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: secure-backend
  namespace: network-security
spec:
  podSelector:
    matchLabels:
      app: backend
  policyTypes:
  - Ingress
  - Egress
  ingress:
  - from:
    - podSelector:
        matchLabels:
          app: frontend
    ports:
    - protocol: TCP
      port: 8080
  egress:
  - to:
    - podSelector:
        matchLabels:
          app: database
    ports:
    - protocol: TCP
      port: 5432
EOF
```
`ports` always means the port that is being connected to. In `ingress` that is a port of the backend, in `egress` one of the database.

### Check your work
```bash
kubectl describe networkpolicy secure-backend -n network-security
```
```output
  PodSelector:     app=backend
  Allowing ingress traffic:
    To Port: 8080/TCP
    From:
      PodSelector: app=frontend
  Allowing egress traffic:
    To Port: 5432/TCP
    To:
      PodSelector: app=database
  Policy Types: Ingress, Egress
```
Read it like a sentence. If a port and its Pods are in two separate blocks, there is a dash too many in your YAML.

### Good to know
- The backend can't use DNS any more, because port 53 isn't allowed. The question says "only", so that is right here. In practice you would add a rule for DNS, or the backend can't find its database by name.

## Question 2: TLS-Enabled Ingress

The certificate is already there as a Secret. The Ingress has to name it, together with the hostname it is for. `kubectl create ingress` does both in one rule.

### Create the Ingress
```bash
kubectl create ingress secure-app -n secure-ingress \
  --rule="secure-app.example.com/*=web-service:80,tls=secure-app-tls"
```
The part before the comma is the route, `tls=` names the Secret. The `*` makes the path a prefix, so all pages of the site are covered.

### Check your work
```bash
kubectl describe ingress secure-app -n secure-ingress
```
You want to see this line, and below `Rules` the Service `web-service:80` with an address in brackets:
```output
TLS:
  secure-app-tls terminates secure-app.example.com
```

### Good to know
- The hostname is in the YAML twice, under `rules` and under `tls.hosts`. If you write the manifest by hand, it is easy to forget the second one. The check looks at both.
- The Secret must be in the same namespace as the Ingress. Here it is.

## Question 3: API Security with Pod Security Standards

Ignore the first half of the sentence: PodSecurityPolicy was removed in Kubernetes 1.25. What remains are the Pod Security Standards, and those you switch on with a label on the namespace. Then come a Pod that fits and a Role to read the labels.

### Label the namespace
The setup has already created `api-security`, only the label is missing:
```bash
kubectl label namespace api-security pod-security.kubernetes.io/enforce=baseline
```

### Create the Pod
```bash
kubectl run secure-pod --image=nginx -n api-security
```
That's enough. `baseline` only forbids what reaches out of the container, like `privileged: true`, `hostNetwork` or a `hostPath` volume. A plain nginx Pod has none of it.

### Let the ServiceAccount read the labels
The standard of a namespace is a label, so the right to read the namespace is enough.
```bash
kubectl create role pss-viewer-role --verb=get --resource=namespaces -n api-security
kubectl create rolebinding pss-viewer-binding --role=pss-viewer-role --serviceaccount=api-security:pss-viewer -n api-security
```

### Check your work
```bash
kubectl wait --for=condition=Ready pod/secure-pod -n api-security --timeout=120s
kubectl get namespace api-security --show-labels --as=system:serviceaccount:api-security:pss-viewer
```
With `--as` you make the request as this ServiceAccount. It gets an answer, and the labels include `pod-security.kubernetes.io/enforce=baseline`.

### Good to know
- `baseline` still lets a Pod run as root. The stricter standard is `restricted`: it wants `runAsNonRoot: true` and `allowPrivilegeEscalation: false`, among other things, and would refuse this Pod.
- A Role only reaches as far as its namespace, so the account can read `api-security` and no other namespace. To see all of them it would need a ClusterRole.

## Question 4: Node Metadata Protection

In a cloud, every machine can ask the address 169.254.169.254 for information about itself, sometimes including credentials. Pods shouldn't get at it. A NetworkPolicy has no "deny" rule, so you turn it around: allow everything **except** this one address.

### Create the policy
```bash
kubectl apply -f - <<'EOF'
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: block-metadata
  namespace: metadata-protect
spec:
  podSelector: {}
  policyTypes:
  - Egress
  egress:
  - to:
    - ipBlock:
        cidr: 0.0.0.0/0
        except:
        - 169.254.169.254/32
EOF
```
The empty `podSelector` stands for all Pods in the namespace. `except` needs an address range, and `/32` is the range that contains exactly one address.

### Create the test Pod
```bash
kubectl run test-pod --image=busybox -n metadata-protect --command -- sleep 3600
```
`--command` makes sure that `sleep 3600` ends up in the field `command` and not in `args`. The check reads `command`.

### Check your work
```bash
kubectl wait --for=condition=Ready pod/test-pod -n metadata-protect --timeout=120s
kubectl describe networkpolicy block-metadata -n metadata-protect
kubectl exec test-pod -n metadata-protect -- wget -T 3 -qO- http://169.254.169.254
```
`describe` shows the range `0.0.0.0/0` with the one exception, and `wget` fails.

### Good to know
- This cluster doesn't run in a cloud, so nobody answers on that address, with or without the policy. The failed `wget` alone is therefore no proof here. The description of the policy is.

## Question 5: Binary Verification

A checksum tells you whether a file was changed. You mount the folder of the node read-only, so that the Pod can look at the programs but not touch them, and let it calculate the two hashes.

### Create the Pod
```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: verify-bin
  namespace: binary-verify
spec:
  containers:
  - name: busybox
    image: busybox
    command:
    - sh
    - -c
    - |
      sha256sum /host-bin/kubectl >> /tmp/verified-hashes.txt
      sha256sum /host-bin/kubelet >> /tmp/verified-hashes.txt
      sleep 3600
    volumeMounts:
    - name: host-bin
      mountPath: /host-bin
      readOnly: true
  volumes:
  - name: host-bin
    hostPath:
      path: /usr/bin
      type: Directory
EOF
```
- `hostPath` mounts a folder of the node on which the Pod runs. `readOnly` belongs to the mount in the container, not to the volume.
- The `sleep` at the end keeps the container running. Without it, the Pod would finish, and nobody could read the file.

### Check your work
```bash
kubectl wait --for=condition=Ready pod/verify-bin -n binary-verify --timeout=120s
sleep 5
kubectl exec verify-bin -n binary-verify -- cat /tmp/verified-hashes.txt
```
Two lines, each with 64 characters and the path of the file behind them.

### Good to know
- A hash is only worth something if you compare it. The official ones are at `https://dl.k8s.io/<version>/bin/linux/amd64/kubectl.sha256`, and the CKS likes to ask which of several files doesn't match.
- Don't be surprised that both hashes are equal here. In this cluster (k3s), kubectl and kubelet are one and the same program.

## Question 6: RBAC with Minimal Permissions

"Minimal" has two sides: only the three resources, and only verbs that read. Since all three get the same verbs, `kubectl create role` can do it in one line.

### Create the Role
```bash
kubectl create role app-reader-role --verb=get,list,watch --resource=pods,services,deployments -n rbac-minimize
```
Deployments are in the API group `apps`, Pods and Services in the core group. kubectl looks that up and writes two rules. In YAML you would have to do it yourself.

### Bind it to the ServiceAccount
```bash
kubectl create rolebinding app-reader-binding --role=app-reader-role --serviceaccount=rbac-minimize:app-reader -n rbac-minimize
```

### Check your work
```bash
kubectl auth can-i --list --as=system:serviceaccount:rbac-minimize:app-reader -n rbac-minimize
kubectl auth can-i get secrets --as=system:serviceaccount:rbac-minimize:app-reader -n rbac-minimize
```
The list contains `pods`, `services` and `deployments.apps` with `[get list watch]`. The rest are rights that every account has. The second answer is `no`.

### Good to know
- Never use `*` in a question about minimal rights. `--resource=*` would include the Secrets.

## Question 7: Service Account Caution

By default, every Pod gets a token for the Kubernetes API as a file. An application that never talks to the API doesn't need one, and a stolen token is a gift for an attacker. You can switch this off on the ServiceAccount and on the Pod, and the question wants both.

### Create the ServiceAccount without a token
```bash
kubectl create serviceaccount minimal-sa -n service-account-caution
kubectl patch serviceaccount minimal-sa -n service-account-caution -p '{"automountServiceAccountToken":false}'
```
In the ServiceAccount the field is at the top level. There is no `spec`.

### Create the Deployment
```bash
kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: secure-app
  namespace: service-account-caution
spec:
  replicas: 2
  selector:
    matchLabels:
      app: secure-app
  template:
    metadata:
      labels:
        app: secure-app
    spec:
      serviceAccountName: minimal-sa
      automountServiceAccountToken: false
      containers:
      - name: nginx
        image: nginx
EOF
```
Both lines are settings of the Pod, so they go next to `containers`. If the ServiceAccount and the Pod say different things, the Pod wins.

### Check your work
```bash
kubectl rollout status deployment secure-app -n service-account-caution --timeout=120s
kubectl exec deploy/secure-app -n service-account-caution -- ls /var/run/secrets/kubernetes.io
```
`No such file or directory` is the answer you want: there is no token in the container.

## Question 8: API Server Access Restriction

The policy should hit all Pods except the ones with `role=admin`, and block one destination only. NetworkPolicies can only allow, so you select "everything that isn't admin" and allow all addresses except those of the API server.

### Look up the addresses of the API server
```bash
SERVICE_IP=$(kubectl get service kubernetes -n default -o jsonpath='{.spec.clusterIP}')
ENDPOINT_IP=$(kubectl get endpoints kubernetes -n default -o jsonpath='{.subsets[0].addresses[0].ip}')
echo "$SERVICE_IP $ENDPOINT_IP"
```
There are two, and you need both. Pods call the address of the Service `kubernetes`. On the way, it is replaced with the real address of the API server, and network plugins usually check the policy after that. If you only block the first one, the connection may still work.

### Create the policy
```bash
kubectl apply -f - <<EOF
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: api-server-policy
  namespace: api-restrict
spec:
  podSelector:
    matchExpressions:
    - key: role
      operator: NotIn
      values: ["admin"]
  policyTypes:
  - Egress
  egress:
  - to:
    - ipBlock:
        cidr: 0.0.0.0/0
        except:
        - $SERVICE_IP/32
        - $ENDPOINT_IP/32
EOF
```
`NotIn` also matches Pods that have no label `role` at all. The Pod `admin-pod` isn't selected by any policy, and a Pod without a policy may connect to anything.

### Create the two Pods
```bash
kubectl run admin-pod --image=busybox --labels=role=admin -n api-restrict --command -- sleep 3600
kubectl run restricted-pod --image=busybox --labels=role=restricted -n api-restrict --command -- sleep 3600
```

### Check your work
`nc -z` only tests whether a port can be reached:
```bash
kubectl wait --for=condition=Ready pod/admin-pod pod/restricted-pod -n api-restrict --timeout=120s
sleep 5
kubectl exec admin-pod -n api-restrict -- nc -z -w 3 "$SERVICE_IP" 443 && echo "admin-pod has access"
kubectl exec restricted-pod -n api-restrict -- nc -z -w 3 "$SERVICE_IP" 443 || echo "restricted-pod is blocked"
```
Both messages have to appear. The short wait gives the network plugin time to notice the new Pods.

## Question 9: Secure Container Configuration

The security settings are quickly written. The hard part is that nginx still has to work with them. With a read-only root filesystem it can't write anywhere, so every folder it needs for writing gets an empty volume.

### Create the Pod
```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: secure-container
  namespace: os-hardening
spec:
  containers:
  - name: nginx
    image: nginx
    ports:
    - containerPort: 80
    securityContext:
      runAsUser: 1000
      runAsGroup: 3000
      readOnlyRootFilesystem: true
      capabilities:
        drop: ["ALL"]
        add: ["NET_BIND_SERVICE"]
    volumeMounts:
    - name: tmp
      mountPath: /tmp
    - name: cache
      mountPath: /var/cache/nginx
    - name: run
      mountPath: /var/run
  volumes:
  - name: tmp
    emptyDir: {}
  - name: cache
    emptyDir: {}
  - name: run
    emptyDir: {}
EOF
```
- Capabilities are single rights of the root user. `NET_BIND_SERVICE` is the one for ports below 1024. In YAML you write the names without the prefix `CAP_`.
- `capabilities` and `readOnlyRootFilesystem` exist only on the container. Put the user and the group there as well, the check reads them from the container.
- nginx keeps its cache in `/var/cache/nginx` and its PID file in `/var/run`.

### Check your work
```bash
kubectl wait --for=condition=Ready pod/secure-container -n os-hardening --timeout=120s
kubectl exec secure-container -n os-hardening -- id
kubectl exec secure-container -n os-hardening -- curl -s localhost | grep title
```
User 1000, group 3000, and nginx answers with its start page on port 80.

### Good to know
- How do you find out which folders a program needs? Start it with the read-only filesystem and read `kubectl logs`. The error names the path. Mount an `emptyDir` there and try again.

## Question 10: Seccomp Profile

Seccomp limits which system calls a container may make, that is, what it can ask the Linux kernel for. The Pod uses the profile that the container runtime brings along. The ConfigMap only stores a profile of your own, nothing uses it.

### Create the Pod with the default profile
```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: seccomp-pod
  namespace: seccomp-profile
spec:
  securityContext:
    seccompProfile:
      type: RuntimeDefault
  containers:
  - name: nginx
    image: nginx
EOF
```
`runtime/default` in the question is the old way of writing it, from the time when this was an annotation. In the field it is called `RuntimeDefault`. Set it on the Pod, where the check looks for it.

### Write your own profile into a ConfigMap
```bash
cat > /tmp/profile.json <<'EOF'
{
  "defaultAction": "SCMP_ACT_ERRNO",
  "syscalls": [
    {
      "names": ["exit", "exit_group", "rt_sigreturn", "read", "write", "open"],
      "action": "SCMP_ACT_ALLOW"
    }
  ]
}
EOF
kubectl create configmap seccomp-config --from-file=profile.json=/tmp/profile.json -n seccomp-profile
```
"Allows only" is the part about `defaultAction`: everything is refused with an error, and the list names the exceptions. The key of the ConfigMap has to be `profile.json`.

### Check your work
```bash
kubectl wait --for=condition=Ready pod/seccomp-pod -n seccomp-profile --timeout=120s
kubectl get pod seccomp-pod -n seccomp-profile -o jsonpath='{.spec.securityContext.seccompProfile.type}{"\n"}'
kubectl get configmap seccomp-config -n seccomp-profile -o jsonpath='{.data.profile\.json}' | jq .
```
`RuntimeDefault`, and `jq` prints your profile. If there is a comma too many in the JSON, `jq` complains.

### Good to know
- To really use a profile of your own, its file has to be on the node, below `/var/lib/kubelet/seccomp`. The Pod then refers to it with `type: Localhost` and `localhostProfile`. A ConfigMap isn't enough for that.

## Question 11: Pod Security Standards

You switch on `baseline` with a label, then show that it works: one Pod gets in, one is refused. The refusal is an error message, and error messages don't go to normal output. Keep that in mind when you save it.

### Enforce the standard
```bash
kubectl label namespace pod-security pod-security.kubernetes.io/enforce=baseline
```
kubectl warns you about the existing Pod `privileged-pod`. It keeps running, because the standard is only applied when a Pod is created.

### Create a Pod that complies
```bash
kubectl run compliant-pod --image=nginx -n pod-security
```
The question leaves the image open. A plain Pod asks for no special rights, so `baseline` has nothing against it. Running as root is allowed too, only `restricted` forbids that.

### Try the forbidden Pod and keep the error
```bash
kubectl apply -f - 2> /tmp/violation.txt <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: non-compliant-pod
  namespace: pod-security
spec:
  containers:
  - name: nginx
    image: nginx
    securityContext:
      runAsUser: 0
      privileged: true
EOF
```
`2>` redirects the error output. With a plain `>`, the file would stay empty and the message would appear in your terminal.

### Check your work
```bash
cat /tmp/violation.txt
kubectl wait --for=condition=Ready pod/compliant-pod -n pod-security --timeout=120s
kubectl get pods -n pod-security
```
The file contains `forbidden: violates PodSecurity "baseline:latest"` and names `privileged` as the reason. The list of Pods has no `non-compliant-pod`.

### Good to know
- Did the forbidden Pod get created? Then the label is missing or has a typo. A wrong key is accepted without a word and does nothing.

## Question 12: Secrets Management

The same Secret, used in two ways. As a volume every key becomes a file, as an environment variable you choose a new name for each key.

### Create the Secret
```bash
kubectl create secret generic db-creds -n secrets-management \
  --from-literal=username=admin \
  --from-literal='password=SecretP@ssw0rd'
```
Get used to single quotes around passwords. This one works without them, but a `$` or `!` would be changed by the shell.

### Mount it as files
```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: secure-app
  namespace: secrets-management
spec:
  containers:
  - name: busybox
    image: busybox
    command: ["sleep", "3600"]
    volumeMounts:
    - name: db-creds
      mountPath: /etc/db-creds
      readOnly: true
  volumes:
  - name: db-creds
    secret:
      secretName: db-creds
EOF
```
In a volume the field is called `secretName`. For a ConfigMap it is just `name`, which is a popular mistake.

### Pass it as environment variables
```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: env-app
  namespace: secrets-management
spec:
  containers:
  - name: busybox
    image: busybox
    command: ["sleep", "3600"]
    env:
    - name: DB_USER
      valueFrom:
        secretKeyRef:
          name: db-creds
          key: username
    - name: DB_PASS
      valueFrom:
        secretKeyRef:
          name: db-creds
          key: password
EOF
```

### Check your work
```bash
kubectl wait --for=condition=Ready pod/secure-app pod/env-app -n secrets-management --timeout=120s
kubectl exec secure-app -n secrets-management -- ls /etc/db-creds
kubectl exec env-app -n secrets-management -- env | grep DB_
```
```output
password
username
DB_USER=admin
DB_PASS=SecretP@ssw0rd
```

### Good to know
- If you have the choice, prefer files. Environment variables easily end up in logs and error reports, and they don't change when the Secret does. Mounted files are updated after a short while.

## Question 13: Multi-Tenancy Isolation

Create tenant namespaces with isolation:

```yaml
apiVersion: v1
kind: Namespace
metadata:
  name: tenant-a
---
apiVersion: v1
kind: Namespace
metadata:
  name: tenant-b
---
apiVersion: v1
kind: ResourceQuota
metadata:
  name: tenant-quota
  namespace: tenant-a
spec:
  hard:
    pods: "2"
    limits.cpu: "1"
    limits.memory: 1Gi
---
apiVersion: v1
kind: ResourceQuota
metadata:
  name: tenant-quota
  namespace: tenant-b
spec:
  hard:
    pods: "2"
    limits.cpu: "1"
    limits.memory: 1Gi
---
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: deny-from-tenant-b
  namespace: tenant-a
spec:
  podSelector: {}
  policyTypes:
  - Ingress
  ingress:
  - from:
    - namespaceSelector:
        matchExpressions:
        - key: kubernetes.io/metadata.name
          operator: NotIn
          values:
          - tenant-b
---
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: deny-from-tenant-a
  namespace: tenant-b
spec:
  podSelector: {}
  policyTypes:
  - Ingress
  ingress:
  - from:
    - namespaceSelector:
        matchExpressions:
        - key: kubernetes.io/metadata.name
          operator: NotIn
          values:
          - tenant-a
---
apiVersion: v1
kind: Pod
metadata:
  name: app
  namespace: tenant-a
spec:
  containers:
  - name: nginx
    image: nginx
---
apiVersion: v1
kind: Pod
metadata:
  name: app
  namespace: tenant-b
spec:
  containers:
  - name: nginx
    image: nginx
```

## Question 14: Secure Container Image

Create ConfigMaps for image specifications:

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: image-specs
  namespace: image-security
data:
  base: "alpine:3.14"
  packages: "nginx"
  user: "nginx"
  entrypoint: "nginx -g 'daemon off;'"
---
apiVersion: v1
kind: ConfigMap
metadata:
  name: dockerfile
  namespace: image-security
data:
  Dockerfile: |
    FROM alpine:3.14
    
    RUN apk --no-cache add nginx && \
        rm -rf /var/cache/apk/* && \
        mkdir -p /var/cache/nginx /var/run/nginx && \
        chown -R nginx:nginx /var/cache/nginx /var/run/nginx /var/log/nginx
    
    USER nginx
    
    EXPOSE 80
    
    CMD ["nginx", "-g", "daemon off;"]
---
apiVersion: v1
kind: Pod
metadata:
  name: secure-image-pod
  namespace: image-security
spec:
  containers:
  - name: nginx
    image: nginx:alpine
    securityContext:
      runAsUser: 101
      runAsNonRoot: true
```

## Question 15: Supply Chain Security

Create ConfigMaps for trusted registries and verification:

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: trusted-registries
  namespace: supply-chain
data:
  policy.yaml: |
    apiVersion: apiserver.config.k8s.io/v1
    kind: AdmissionConfiguration
    plugins:
    - name: ImagePolicyWebhook
      configuration:
        imagePolicy:
          repositories:
          - docker.io/library/*
          - k8s.gcr.io/*
---
apiVersion: v1
kind: ConfigMap
metadata:
  name: verify-script
  namespace: supply-chain
data:
  verify.sh: |
    #!/bin/sh
    
    # Verify critical container images
    echo "Verifying image: k8s.gcr.io/kube-apiserver:v1.24.0"
    EXPECTED_SHA="sha256:a874d5c2147124fc0331c8ad9bd89c259181d06faa8bba6b277217bfdc5e8ad9"
    echo "Expected SHA: $EXPECTED_SHA"
    
    echo "Verifying image: k8s.gcr.io/kube-controller-manager:v1.24.0"
    EXPECTED_SHA="sha256:a7ed87380344dbad669a17fa4ceb5d6c7dc2c9cd8dd676f9046d48336a97082a"
    echo "Expected SHA: $EXPECTED_SHA"
---
apiVersion: v1
kind: Pod
metadata:
  name: verification-pod
  namespace: supply-chain
spec:
  containers:
  - name: verify
    image: busybox
    command: ["/bin/sh", "/scripts/verify.sh"]
    volumeMounts:
    - name: script-volume
      mountPath: /scripts
  volumes:
  - name: script-volume
    configMap:
      name: verify-script
      defaultMode: 0744
```

## Question 16: Static Analysis

Analyze and fix a deployment:

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: security-analysis
  namespace: static-analysis
data:
  analysis-results: |
    {
      "score": 3,
      "scoring": {
        "critical": 0,
        "high": 2,
        "medium": 3
      },
      "results": [
        {"rule": "RunAsNonRoot", "points": -5},
        {"rule": "PrivilegedContainer", "points": -8},
        {"rule": "ReadOnlyRootFilesystem", "points": -3},
        {"rule": "DropCapabilities", "points": -2}
      ]
    }
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: secure-deployment
  namespace: static-analysis
spec:
  replicas: 1
  selector:
    matchLabels:
      app: secure-app
  template:
    metadata:
      labels:
        app: secure-app
    spec:
      securityContext:
        runAsNonRoot: true
        runAsUser: 1000
      containers:
      - name: app
        image: nginx:alpine
        securityContext:
          allowPrivilegeEscalation: false
          readOnlyRootFilesystem: true
          capabilities:
            drop:
            - ALL
            add:
            - NET_BIND_SERVICE
        resources:
          limits:
            cpu: "100m"
            memory: "128Mi"
          requests:
            cpu: "50m"
            memory: "64Mi"
        volumeMounts:
        - name: tmp
          mountPath: /tmp
        - name: var-run
          mountPath: /var/run
      volumes:
      - name: tmp
        emptyDir: {}
      - name: var-run
        emptyDir: {}
```

## Question 17: Runtime Security

Implement runtime security measures:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: immutable-container
  namespace: runtime-security
spec:
  containers:
  - name: nginx
    image: nginx:alpine
    securityContext:
      readOnlyRootFilesystem: true
    volumeMounts:
    - name: tmp
      mountPath: /tmp
    - name: var-cache-nginx
      mountPath: /var/cache/nginx
    - name: var-run
      mountPath: /var/run
  volumes:
  - name: tmp
    emptyDir: {}
  - name: var-cache-nginx
    emptyDir: {}
  - name: var-run
    emptyDir: {}
---
apiVersion: v1
kind: ConfigMap
metadata:
  name: falco-rules
  namespace: runtime-security
data:
  rules.yaml: |
    - rule: Terminal shell in container
      desc: A shell was spawned by a pod in the cluster
      condition: container and container.image != "shell-allowed" and proc.name = bash
      output: Shell spawned in a container (pod=%k.pod.name container=%container.name shell=%proc.name)
      priority: WARNING
    
    - rule: Package Management Detected
      desc: Package management command executed in container
      condition: container and (proc.name = apt or proc.name = apt-get or proc.name = apk)
      output: Package management command executed (pod=%k.pod.name container=%container.name command=%proc.cmdline)
      priority: WARNING
    
    - rule: Sensitive File Access
      desc: Sensitive file accessed in container
      condition: container and fd.name startswith /etc/shadow
      output: Sensitive file accessed (pod=%k.pod.name container=%container.name file=%fd.name)
      priority: CRITICAL
---
apiVersion: apps/v1
kind: DaemonSet
metadata:
  name: audit-daemon
  namespace: runtime-security
spec:
  selector:
    matchLabels:
      app: audit-daemon
  template:
    metadata:
      labels:
        app: audit-daemon
    spec:
      containers:
      - name: falco
        image: falcosecurity/falco:latest
        securityContext:
          privileged: true
        volumeMounts:
        - name: rules
          mountPath: /etc/falco/rules.d/
        - name: dev
          mountPath: /dev
        - name: proc
          mountPath: /host/proc
          readOnly: true
      volumes:
      - name: rules
        configMap:
          name: falco-rules
      - name: dev
        hostPath:
          path: /dev
      - name: proc
        hostPath:
          path: /proc
```

## Question 18: Audit Logging

Configure audit logging:

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: audit-policy
  namespace: audit-logging
data:
  policy.yaml: |
    apiVersion: audit.k8s.io/v1
    kind: Policy
    rules:
    # Don't log read-only operations on configmaps or secrets
    - level: None
      verbs: ["get", "list", "watch"]
      resources:
      - group: ""
        resources: ["configmaps", "secrets"]
    
    # Log auth at metadata level
    - level: Metadata
      userGroups: ["system:authenticated", "system:unauthenticated"]
      stages:
      - "RequestReceived"
    
    # Log auth failures at Request level
    - level: Request
      responseStatus:
        code: "4*"
      resources:
      - group: ""
        resources: ["*"]
    
    # Log pod operations at RequestResponse level
    - level: RequestResponse
      resources:
      - group: ""
        resources: ["pods"]
      verbs: ["create", "delete"]
    
    # Default rule for all other requests
    - level: Metadata
---
apiVersion: v1
kind: Pod
metadata:
  name: audit-viewer
  namespace: audit-logging
spec:
  serviceAccountName: audit-viewer-sa
  containers:
  - name: viewer
    image: busybox
    command: ["sleep", "3600"]
    volumeMounts:
    - name: audit-logs
      mountPath: /var/log/kubernetes/audit
      readOnly: true
  volumes:
  - name: audit-logs
    hostPath:
      path: /var/log/kubernetes/audit
      type: Directory
```

## Question 19: Malicious Activity Detection

Create detection rules and isolation policy:

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: threat-detection
  namespace: malicious-detection
data:
  rules.yaml: |
    - rule: Unusual Network Communication
      description: Detects connections to suspicious IPs or unusual ports
      indicators:
        - connections to non-standard ports (outside common ranges)
        - connections to known malicious IPs
        - high volume of outbound connections
    
    - rule: Crypto Mining Detection
      description: Detects potential crypto mining activities
      indicators:
        - high CPU usage for extended periods
        - connections to mining pools
        - presence of mining binary signatures
    
    - rule: Privilege Escalation
      description: Detects attempts to gain higher privileges
      indicators:
        - use of sudo or su commands
        - modification of sudoers files
        - usage of setuid binaries
        - container escape attempts
---
apiVersion: v1
kind: Pod
metadata:
  name: detector
  namespace: malicious-detection
spec:
  containers:
  - name: detector
    image: busybox
    command: ["/bin/sh", "-c"]
    args:
    - |
      while true; do
        echo "Running threat detection checks..."
        sleep 60
      done
---
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: isolate-compromised
  namespace: malicious-detection
spec:
  podSelector:
    matchLabels:
      security-status: compromised
  policyTypes:
  - Ingress
  - Egress
  ingress: []  # Deny all ingress
  egress:
  - to:  # Allow DNS resolution only
    - namespaceSelector: {}
      podSelector:
        matchLabels:
          k8s-app: kube-dns
    ports:
    - port: 53
      protocol: UDP
```

## Question 20: Cilium Pod-to-Pod Encryption

Implement pod-to-pod encryption with Cilium:

```yaml
apiVersion: v1
kind: Namespace
metadata:
  name: secure-comms
---
apiVersion: v1
kind: ConfigMap
metadata:
  name: cilium-encryption
  namespace: cilium-encryption
data:
  encryption-config.yaml: |
    # Key rotation mechanism
    Key rotation is handled automatically by Cilium. Keys are rotated periodically to ensure 
    perfect forward secrecy. The rotation interval is configurable.
    
    # IPSec encryption method
    Cilium uses IPSec with ESP in tunnel mode for encryption. The encryption and authentication 
    algorithms used are AES-GCM for encryption and SHA-256 for authentication.
    
    # Transparent encryption approach
    Encryption is performed transparently without requiring changes to the application. 
    The encryption happens at the network layer and is transparent to the pods.
---
apiVersion: v1
kind: Pod
metadata:
  name: secure-pod-a
  namespace: secure-comms
  annotations:
    io.cilium.proxy-visibility: "<Ingress/80/TCP/HTTP>"
  labels:
    app: secure-app
    io.cilium.encryption: "enabled"
spec:
  containers:
  - name: nginx
    image: nginx
---
apiVersion: v1
kind: Pod
metadata:
  name: secure-pod-b
  namespace: secure-comms
  annotations:
    io.cilium.proxy-visibility: "<Egress/80/TCP/HTTP>"
  labels:
    app: secure-app
    io.cilium.encryption: "enabled"
spec:
  containers:
  - name: nginx
    image: nginx
``` 