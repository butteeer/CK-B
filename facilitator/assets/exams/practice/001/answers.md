# Practice Questions - Solutions

## Question 1: Send a fifth of the traffic to a canary

A canary is a small number of Pods with the new version, running next to the old one. The Service only looks at the label `app=shop`, so it sends traffic to both Deployments. The share is decided by the number of Pods: 1 new and 4 old make one in five.

### Create the canary Deployment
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
```
The selector needs both labels. `app=shop` alone would also match the Pods of `shop-v1`, and two Deployments with overlapping selectors is asking for trouble.

### Make room for it
```bash
kubectl scale deployment shop-v1 --replicas=4 -n canary
```

### Check your work
```bash
kubectl rollout status deployment shop-v2 -n canary --timeout=120s
kubectl rollout status deployment shop-v1 -n canary --timeout=120s
kubectl get pods -n canary -L version
```
Five Pods, four with `v1` and one with `v2`. `-L version` shows the label as a column of its own.

### Good to know
- To give the new version more traffic, move Pods from one Deployment to the other. When it has proven itself, scale `shop-v1` down to 0.

## Question 2: Tell a container about its own Pod

You can't know the IP address or the node when you write the manifest. Kubernetes can fill them in when the Pod starts: `fieldRef` copies a field of the Pod into a variable. In the documentation this is called the [downward API](https://kubernetes.io/docs/concepts/workloads/pods/downward-api/).

### Create the Pod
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
`fieldPath` is the place where you would find the value in `kubectl get pod whoami -o yaml`. The name is below `metadata`, the node below `spec`, the IP address below `status`.

### Check your work
```bash
kubectl wait --for=condition=Ready pod/whoami -n downward --timeout=120s
kubectl exec whoami -n downward -- env | grep -E 'POD_|NODE_'
kubectl get pod whoami -n downward -o wide
```
The values in the container are the same as in the last output.

### Good to know
- Only a few fields can be used this way. If you pick one that isn't supported, the API server rejects the Pod with a clear message.

## Question 3: Keep enough Pods running during maintenance

Draining a node evicts its Pods. A PodDisruptionBudget limits how many of them may be gone at the same time. It finds the Pods by their label, not by the name of the Deployment.

### Create the budget
```bash
kubectl create poddisruptionbudget checkout-pdb --selector=app=checkout --min-available=2 -n checkout
```

### Check your work
```bash
kubectl get pdb checkout-pdb -n checkout
```
```output
NAME           MIN AVAILABLE   MAX UNAVAILABLE   ALLOWED DISRUPTIONS   AGE
checkout-pdb   2               N/A               1                     5s
```
`ALLOWED DISRUPTIONS` is the column to read: three Pods are running, two have to stay, so one may go. If it says 0 for longer than a few seconds, the selector is probably wrong.

### Good to know
- `--max-unavailable=1` gives the same guarantee for three replicas and is accepted too.
- The budget only counts for evictions, like those of `kubectl drain`. It can't help when a node crashes, and `kubectl delete pod` ignores it.

## Question 4: Spread Pods evenly over the nodes

The three requirements in the question are three fields: the label of the nodes is `topologyKey`, the allowed difference is `maxSkew`, and "must not be scheduled" is `whenUnsatisfiable: DoNotSchedule`. What the question doesn't mention is the fourth field, the label selector. It says which Pods to count.

### Add the constraint to the Pod template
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
`kubectl patch` also takes YAML, and that is easier to read than JSON. With `kubectl edit`, put the block next to `containers`.

If you leave out the selector, no Pod is counted and the constraint does nothing.

### Check your work
```bash
kubectl rollout status deployment web -n spread --timeout=120s
kubectl get pods -n spread -o wide
```
All three Pods are new and `Running`, and they are spread over the nodes.

### Good to know
- `ScheduleAnyway` would turn the rule into a wish.
- The rule is only checked at the moment a Pod is placed. During an update the old Pods are counted too, so the final result can be a little uneven. Kubernetes doesn't move running Pods around to correct it.

## Question 5: Find out why a Pod stays Pending

`Pending` nearly always means that the scheduler has found no node. It writes the reason into the events of the Pod.

### Read the reason
```bash
kubectl describe pods -n reports
```
At the end you find `FailedScheduling` with `Insufficient cpu` for every node. Now look at the requests a few lines higher: `cpu: 100`. That is not 100 millicores, it is 100 whole CPUs. No node has that many. The missing letter `m` is the whole mistake.

### Correct the request
```bash
kubectl set resources deployment reports --requests=cpu=100m -n reports
```
Only the CPU is changed, the memory request stays as it is.

### Check your work
```bash
kubectl rollout status deployment reports -n reports --timeout=120s
kubectl get deployment reports -n reports -o jsonpath='{.spec.template.spec.containers[0].resources}{"\n"}'
```
```output
{"requests":{"cpu":"100m","memory":"64Mi"}}
```

### Good to know
- The scheduler compares **requests**, not the real usage. A node can be idle and still have no room. `kubectl describe node` shows what is already promised, under `Allocated resources`.

## Question 6: Take away permissions that are not needed

The binding is fine, only the Role is too generous. Permissions in RBAC can only be granted, never forbidden. So you don't add a rule against Secrets, you replace the whole list with what is needed.

### Look at the Role
```bash
kubectl describe role ci-role -n ci
```
There is a `*` for all verbs, and `secrets` and `configmaps` are in the list of resources.

### Replace the rules
```bash
kubectl create role ci-role --verb=get,list,watch --resource=pods -n ci --dry-run=client -o yaml | kubectl replace -f -
```
`--dry-run=client` only builds the new version, and `replace` puts it in the place of the old one. The binding refers to the Role by name, so it keeps working. In an editor you would do the same with `kubectl edit role ci-role -n ci`.

### Check your work
```bash
kubectl auth can-i list pods --as=system:serviceaccount:ci:ci-bot -n ci
kubectl auth can-i delete pods --as=system:serviceaccount:ci:ci-bot -n ci
kubectl auth can-i get secrets --as=system:serviceaccount:ci:ci-bot -n ci
```
```output
yes
no
no
```

## Question 7: Protect a Secret against changes

There is a field for exactly this, `immutable`. It sits at the top level of the Secret, next to `data`.

### Set the field
```bash
kubectl patch secret api-key -n payments -p '{"immutable":true}'
```
No quotes around `true`. The field wants a boolean, not a text.

### Check your work
Try to change the Secret. It has to fail:
```bash
kubectl get secret api-key -n payments -o jsonpath='{.immutable}{"\n"}'
kubectl patch secret api-key -n payments -p '{"stringData":{"key":"other"}}'
```
The first command prints `true`. The second one is refused with `field is immutable when 'immutable' is set`.

### Good to know
- There is no way back. To change the content or to remove the protection, you have to delete the Secret and create it again.
- ConfigMaps have the same field.

## Question 8: Process a batch in parallel

Three settings of the Job do the work: `completions` is how many Pods have to succeed, `parallelism` is how many run at once, and `completionMode: Indexed` gives each one a number. Without the last one, `JOB_COMPLETION_INDEX` doesn't exist.

### Create the Job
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
```

### Wait until it has finished
```bash
kubectl wait --for=condition=complete job/process-files -n batch --timeout=180s
```

### Check your work
```bash
kubectl get job process-files -n batch
kubectl logs -n batch -l job-name=process-files --prefix
```
The Job shows `6/6`, and every Pod has reported a different number from 0 to 5.

### Good to know
- `kubectl create job` has no flags for these settings. Use it with `--dry-run=client -o yaml` for the frame, and `kubectl explain job.spec` for the names of the fields.

## Question 9: Empty a node for maintenance

`kubectl drain` does both parts of the job. It marks the node so that no new Pods arrive, then it evicts the Pods that are there. The Deployment starts replacements on the other nodes.

### Find the node
```bash
NODE=$(kubectl get nodes -l maintenance=planned -o jsonpath='{.items[0].metadata.name}')
echo "$NODE"
```

### Drain it
```bash
kubectl drain "$NODE" --ignore-daemonsets --delete-emptydir-data --timeout=180s
```
Without the first flag the command stops, because the Pods of DaemonSets can't be moved: each belongs to its node and would come right back. The second flag agrees to losing the data in `emptyDir` volumes. kubectl tells you when you need one of them, so you can also start without flags and add what it asks for.

### Check your work
```bash
kubectl get nodes
kubectl rollout status deployment api -n maintenance --timeout=120s
kubectl get pods -n maintenance -o wide
```
The node is `Ready,SchedulingDisabled`, and the four `api` Pods run on other nodes.

### Good to know
- `kubectl cordon` would only do the first half: no new Pods, but the old ones stay.
- After the maintenance, `kubectl uncordon` opens the node again. Don't do it here, the question ends with the empty node.

## Question 10: Block outgoing traffic but keep DNS

As soon as a policy with the type `Egress` selects a Pod, all its outgoing traffic is blocked except for what you list. So you list one thing, port 53. DNS normally uses UDP and switches to TCP for large answers, which is why both are needed.

### Create the policy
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
```
- The empty `podSelector` applies to all Pods in the namespace.
- The rule has no `to`, so port 53 is allowed at any address.
- `Ingress` isn't mentioned in `policyTypes`. That is what leaves incoming traffic alone.

### Check your work
```bash
sleep 5
kubectl exec client -n locked-down -- nslookup kubernetes.default.svc.cluster.local
kubectl exec client -n locked-down -- sh -c 'nc -w 3 "$KUBERNETES_SERVICE_HOST" 443 < /dev/null' || echo blocked
```
The lookup returns an address, the connection to the API server ends with `blocked`.

### Good to know
- Forgetting DNS is the classic mistake with egress policies. The application then reports unknown hosts, and nobody thinks of a network policy.
