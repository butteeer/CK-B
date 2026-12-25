# Practice Questions - Solutions

## Question 1: Send a fifth of the traffic to a canary

The Service selects Pods by `app=shop` only, so Pods of both Deployments receive traffic. The share of each version follows from its number of Pods.

```bash
kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: shop-v2
  namespace: canary
spec:
  replicas: 1
  selector:
    matchLabels:
      app: shop
      version: v2
  template:
    metadata:
      labels:
        app: shop
        version: v2
    spec:
      containers:
        - name: app
          image: nginx:1.28-alpine
EOF
kubectl scale deployment shop-v1 -n canary --replicas=4
```

## Question 2: Tell a container about its own Pod

`fieldRef` copies a field of the Pod into an environment variable. This is called the downward API.

```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: whoami
  namespace: downward
spec:
  containers:
    - name: whoami
      image: busybox:1.36
      command: ["sleep", "3600"]
      env:
        - name: POD_NAME
          valueFrom:
            fieldRef:
              fieldPath: metadata.name
        - name: POD_IP
          valueFrom:
            fieldRef:
              fieldPath: status.podIP
        - name: NODE_NAME
          valueFrom:
            fieldRef:
              fieldPath: spec.nodeName
EOF
```

## Question 3: Keep enough Pods running during maintenance

```bash
kubectl create poddisruptionbudget checkout-pdb -n checkout --selector=app=checkout --min-available=2
```

With three replicas, `maxUnavailable: 1` gives the same guarantee and is accepted too.

Check how many Pods may be evicted right now:

```bash
kubectl get pdb checkout-pdb -n checkout
```

## Question 4: Spread Pods evenly over the nodes

```bash
kubectl patch deployment web -n spread --patch '
spec:
  template:
    spec:
      topologySpreadConstraints:
        - maxSkew: 1
          topologyKey: kubernetes.io/hostname
          whenUnsatisfiable: DoNotSchedule
          labelSelector:
            matchLabels:
              app: web
'
```

`whenUnsatisfiable: ScheduleAnyway` would only be a preference. See where the Pods run:

```bash
kubectl get pods -n spread -o wide
```

## Question 5: Find out why a Pod stays Pending

The events of the Pod show `Insufficient cpu`:

```bash
kubectl describe pods -n reports
```

The request is `100`, which means 100 whole CPUs. One tenth of a CPU is `100m`.

```bash
kubectl set resources deployment reports -n reports --requests=cpu=100m,memory=64Mi
```

## Question 6: Take away permissions that are not needed

```bash
kubectl create role ci-role -n ci --verb=get,list,watch --resource=pods --dry-run=client -o yaml | kubectl replace -f -
```

Test the result as the ServiceAccount:

```bash
kubectl auth can-i --list -n ci --as=system:serviceaccount:ci:ci-bot
```

## Question 7: Protect a Secret against changes

```bash
kubectl patch secret api-key -n payments -p '{"immutable": true}'
```

This cannot be undone. To change an immutable Secret, it has to be deleted and created again.

## Question 8: Process a batch in parallel

Kubernetes only sets `JOB_COMPLETION_INDEX` when `completionMode` is `Indexed`.

```bash
kubectl apply -f - <<'EOF'
apiVersion: batch/v1
kind: Job
metadata:
  name: process-files
  namespace: batch
spec:
  completions: 6
  parallelism: 2
  completionMode: Indexed
  template:
    spec:
      restartPolicy: Never
      containers:
        - name: worker
          image: busybox:1.36
          command: ["sh", "-c", "echo processing file $JOB_COMPLETION_INDEX; sleep 2"]
EOF
kubectl wait --for=condition=complete job/process-files -n batch --timeout=120s
```

## Question 9: Empty a node for maintenance

`kubectl drain` first marks the node as unschedulable and then evicts its Pods.

```bash
node=$(kubectl get nodes -l maintenance=planned -o jsonpath='{.items[0].metadata.name}')
kubectl drain "$node" --ignore-daemonsets --delete-emptydir-data --timeout=120s
```

Once the maintenance is done, `kubectl uncordon` lets Pods onto the node again. Do not run it for this question.

## Question 10: Block outgoing traffic but keep DNS

As soon as a policy with the type `Egress` selects a Pod, everything that is not listed is blocked.

```bash
kubectl apply -f - <<'EOF'
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: dns-only
  namespace: locked-down
spec:
  podSelector: {}
  policyTypes:
    - Egress
  egress:
    - ports:
        - protocol: UDP
          port: 53
        - protocol: TCP
          port: 53
EOF
sleep 5
```

Test it. The lookup works, the connection does not:

```bash
kubectl exec client -n locked-down -- nslookup kubernetes.default.svc.cluster.local
kubectl exec client -n locked-down -- sh -c 'nc -w 3 "$KUBERNETES_SERVICE_HOST" 443 < /dev/null' || echo blocked
```
