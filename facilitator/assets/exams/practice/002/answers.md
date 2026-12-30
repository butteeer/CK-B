# CKA Practice Questions - Solutions

## Question 1: Repair name resolution in the cluster

Pods ask the Service `kube-dns`, and the Service passes the question on to CoreDNS. If every lookup fails, one of the two is broken. Check them in this order: is CoreDNS running, and does the Service know its Pod?

### Find the broken part
```bash
kubectl get pods -n kube-system -l k8s-app=kube-dns
kubectl get endpoints kube-dns -n kube-system
kubectl describe service kube-dns -n kube-system | grep Selector
```
CoreDNS is `Running`, so it isn't the problem. But the Service has no endpoints (`<none>`): it finds no Pod it could send anything to. The last line shows why. It selects `k8s-app=coredns`, while the Pod from the first command has the label `k8s-app=kube-dns`.

### Correct the selector
```bash
kubectl set selector service kube-dns k8s-app=kube-dns -n kube-system
```
The name is historical. CoreDNS replaced a program called kube-dns, and the Service and the label kept the old name.

### Check your work
```bash
sleep 5
kubectl get endpoints kube-dns -n kube-system
kubectl exec probe -n lookup -- nslookup kubernetes.default.svc.cluster.local
```
The Service has an address again, and the lookup returns the cluster IP of `kubernetes`.

### Good to know
- A Service without endpoints is one of the most common faults there is. The reason is nearly always a selector that doesn't match, or Pods that aren't ready.

## Question 2: Get a Pod past its init container

As long as an init container fails, the real container isn't even started. That's why the logs of the Deployment look empty at first: you have to ask for the init container by name.

### Read what it says
```bash
kubectl get pods -n startup
kubectl logs deployment/ledger -n startup -c check-config
```
The status is `Init:Error` or `Init:CrashLoopBackOff`, and the log has the answer: `MODE is 'draft' but must be 'live'`.

### Correct the ConfigMap
```bash
kubectl patch configmap ledger-config -n startup -p '{"data":{"MODE":"live"}}'
kubectl rollout restart deployment ledger -n startup
```
The restart only saves time. The init container would read the new value at its next attempt, but Kubernetes waits longer after every failure, up to five minutes.

### Check your work
```bash
kubectl rollout status deployment ledger -n startup --timeout=120s
kubectl get pods -n startup
```
The Pod is `1/1` and `Running`.

### Good to know
- You don't know the name of the init container? `kubectl describe pod` lists it under `Init Containers`.

## Question 3: Stop a container from being killed

The restarted container looks healthy for a moment, so its current state doesn't help. Kubernetes also remembers how the run before ended. That is the `Last State`.

### Read the reason
```bash
kubectl wait pod -l app=importer -n imports --for=jsonpath='{.status.containerStatuses[0].lastState.terminated.reason}' --timeout=90s
kubectl describe pods -n imports | grep -A 5 'Last State'
```
You see `Reason: OOMKilled` and `Exit Code: 137`. OOM means "out of memory": the container wanted more than its limit, and the kernel stopped it. The limit is `24Mi`, the application loads 60 MB. That can't work.

### Write it down
```bash
echo OOMKilled > /tmp/exam/importer/reason.txt
```
Do this before you repair the Deployment. The new Pod has no last state any more.

### Give it more memory
```bash
kubectl set resources deployment importer --requests=memory=64Mi --limits=memory=128Mi -n imports
```

### Check your work
```bash
kubectl rollout status deployment importer -n imports --timeout=120s
sleep 10
kubectl get pods -n imports
cat /tmp/exam/importer/reason.txt
```
The new Pod is `Running`, and `RESTARTS` stays at 0.

### Good to know
- With too little CPU, a container only gets slower. With too little memory it dies. So a memory limit needs some reserve.

## Question 4: Expose an application by its port name

A Service can point to the name of a port instead of its number. The name has to exist in the Pod first, so start with the Deployment.

### Name the container port
```bash
kubectl patch deployment catalog -n catalog --patch '
spec:
  template:
    spec:
      containers:
      - name: nginx
        ports:
        - name: web
          containerPort: 80
'
```
`name: nginx` tells kubectl which container you mean. `kubectl create deployment` named it after the image.

### Create the Service
`kubectl expose` can't set the node port, so write it down:
```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Service
metadata:
  name: catalog
  namespace: catalog
spec:
  type: NodePort
  selector:
    app: catalog
  ports:
  - port: 8080
    targetPort: web
    nodePort: 30180
EOF
```
Three ports, three jobs: `port` is the one of the Service, `targetPort` the one of the Pod, and `nodePort` is opened on every node.

### Check your work
```bash
kubectl rollout status deployment catalog -n catalog --timeout=120s
kubectl get service catalog -n catalog
kubectl get endpoints catalog -n catalog
```
Two addresses end with `:80`. So the Service has translated the name `web` into the right port.

### Good to know
- The advantage shows later. If the application moves to another port, you change the Deployment, and the Service keeps working.

## Question 5: Use a disk that belongs to one node

A `local` volume is a folder on one certain node. Kubernetes can't create such volumes by itself and can't move them. So you have to write the volume yourself, and tell the scheduler where it is.

### Create the StorageClass
```bash
kubectl apply -f - <<'EOF'
apiVersion: storage.k8s.io/v1
kind: StorageClass
metadata:
  name: node-disk
provisioner: kubernetes.io/no-provisioner
volumeBindingMode: WaitForFirstConsumer
EOF
```
`WaitForFirstConsumer` means: wait with the choice of the volume until a Pod needs it. Otherwise the claim could take a disk on a node where the Pod isn't allowed to run.

### Create the volume
```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: PersistentVolume
metadata:
  name: node-disk-1
spec:
  capacity:
    storage: 1Gi
  accessModes:
  - ReadWriteOnce
  storageClassName: node-disk
  local:
    path: /tmp
  nodeAffinity:
    required:
      nodeSelectorTerms:
      - matchExpressions:
        - key: disk
          operator: In
          values: ["fast"]
EOF
```
`nodeAffinity` is mandatory for the type `local`. It works like the one of a Pod, and it's the reason why the Pod below lands on the right node without any rule of its own.

### Create the claim and the Pod
```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: cache
  namespace: edge
spec:
  accessModes:
  - ReadWriteOnce
  storageClassName: node-disk
  resources:
    requests:
      storage: 1Gi
---
apiVersion: v1
kind: Pod
metadata:
  name: cache
  namespace: edge
spec:
  containers:
  - name: cache
    image: busybox:1.36
    command: ["sleep", "3600"]
    volumeMounts:
    - name: cache
      mountPath: /cache
  volumes:
  - name: cache
    persistentVolumeClaim:
      claimName: cache
EOF
```

### Check your work
```bash
kubectl wait pod cache -n edge --for=condition=Ready --timeout=120s
kubectl get pvc cache -n edge
kubectl get pod cache -n edge -o wide
kubectl get nodes -l disk=fast
```
The claim is `Bound` to `node-disk-1`, and the Pod runs on the node with the label.

### Good to know
- A claim that stays `Pending` with the event `waiting for first consumer` is not broken. It waits for a Pod.

## Question 6: Let only the right tier through

"Pods with this label **in** that namespace" are two conditions that have to be true together. In a NetworkPolicy, a single dash decides whether they mean "and" or "or".

### Create the policy
```bash
kubectl apply -f - <<'EOF'
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: db-access
  namespace: data
spec:
  podSelector:
    matchLabels:
      app: db
  policyTypes:
  - Ingress
  ingress:
  - from:
    - namespaceSelector:
        matchLabels:
          kubernetes.io/metadata.name: web
      podSelector:
        matchLabels:
          tier: backend
    ports:
    - protocol: TCP
      port: 80
EOF
```
- `podSelector` has no dash of its own. It belongs to the same entry as `namespaceSelector`, so both must match. With a dash in front, there would be two entries, and every Pod in `web` would get in.
- `kubernetes.io/metadata.name` is a label that every namespace has automatically. Its value is the name.
- The policy belongs in the namespace of the Pods it protects, here `data`.

### Check your work
```bash
sleep 5
kubectl exec client -n web -- wget -q -T 4 -O /dev/null http://db.data && echo "web: open"
kubectl exec client -n jobs -- wget -q -T 4 -O /dev/null http://db.data || echo "jobs: blocked"
```
Both messages appear. Always test the forbidden way too. A policy that lets everybody in looks fine from the allowed side.

## Question 7: Work with a resource type you do not know

You don't need documentation. A CustomResourceDefinition contains a description of its fields, and `kubectl explain` prints it just like it does for Pods.

### Find the type
```bash
kubectl get crd | grep platform.example
echo managedstores.platform.example > /tmp/exam/crd/name.txt
```

### Find out the fields
```bash
kubectl api-resources --api-group=platform.example
kubectl explain managedstores.spec
```
The first command shows the `APIVERSION` and the `KIND` for your manifest. The second lists the fields: `engineType`, `memberCount` and `volumeSize`, each with its type and a sentence about it. All three are required.

### Create the resource
```bash
kubectl apply -f - <<'EOF'
apiVersion: platform.example/v1beta1
kind: ManagedStore
metadata:
  name: orders
  namespace: platform
spec:
  engineType: postgres
  memberCount: 2
  volumeSize: 10Gi
EOF
```

### Check your work
```bash
kubectl get managedstores orders -n platform -o jsonpath='{.spec}{"\n"}'
cat /tmp/exam/crd/name.txt
```
```output
{"engineType":"postgres","memberCount":2,"volumeSize":"10Gi"}
managedstores.platform.example
```

### Good to know
- `kubectl explain managedstores --recursive` prints all fields at once. That's handy when a type has many levels.

## Question 8: Combine settings and a password in one folder

The hint is "using a single volume". A normal volume has one source, either a ConfigMap or a Secret. The type `projected` puts several sources into one folder.

### Create the Pod
```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: reader
  namespace: combined
spec:
  containers:
  - name: reader
    image: busybox:1.36
    command: ["sleep", "3600"]
    volumeMounts:
    - name: app
      mountPath: /etc/app
      readOnly: true
  volumes:
  - name: app
    projected:
      sources:
      - configMap:
          name: app-settings
      - secret:
          name: app-login
          items:
          - key: password
            path: login/password
EOF
```
Each key becomes a file with the name of the key. That is fine for `mode`. The password should be one folder deeper, and `items` sets its path. And note: inside `projected` it's `secret.name`, not `secretName` as in a normal Secret volume.

### Check your work
```bash
kubectl wait pod reader -n combined --for=condition=Ready --timeout=120s
kubectl exec reader -n combined -- cat /etc/app/mode
kubectl exec reader -n combined -- cat /etc/app/login/password
```
You see `production` and `blue-heron-42`. They may stand on the same line, because the files don't end with a line break.

## Question 9: Give a new colleague access with a certificate

Kubernetes has no list of users. Whoever shows a certificate signed by the cluster is the user named in it, in the field `CN`. So this takes two parts: get the certificate signed, then give the name `mira` some permissions.

### Send in the request and approve it
```bash
kubectl apply -f - <<EOF
apiVersion: certificates.k8s.io/v1
kind: CertificateSigningRequest
metadata:
  name: mira
spec:
  request: $(base64 -w0 < /tmp/exam/mira/mira.csr)
  signerName: kubernetes.io/kube-apiserver-client
  usages:
  - client auth
EOF
kubectl certificate approve mira
```
The request has to be base64 in a single line, and that is what `-w0` is for. This time `EOF` has no quotes, because the shell should replace `$(...)`.

### Save the certificate
```bash
kubectl wait csr mira --for=jsonpath='{.status.certificate}' --timeout=30s
kubectl get csr mira -o jsonpath='{.status.certificate}' | base64 -d > /tmp/exam/mira/mira.crt
```
Don't forget `base64 -d`. The file should start with `-----BEGIN CERTIFICATE-----`.

### Give her the permissions
```bash
kubectl create role deployment-viewer --verb=get,list --resource=deployments -n team-a
kubectl create rolebinding mira-deployments --role=deployment-viewer --user=mira -n team-a
```

### Check your work
```bash
openssl x509 -in /tmp/exam/mira/mira.crt -noout -subject
kubectl auth can-i list deployments --as=mira -n team-a
kubectl auth can-i delete deployments --as=mira -n team-a
```
The certificate is for `CN = mira`. The answers are `yes` and `no`.

### Good to know
- A certificate can't be taken back, it's valid until it expires. To lock somebody out, you remove the RoleBinding.

## Question 10: Send two paths to two applications

One host, two paths, two backends. You don't have to write "all other requests" as a special rule: the path `/` matches everything, and the longer path wins.

### Create the Ingress
```bash
kubectl create ingress store --class=traefik -n store \
  --rule="store.example/api*=api:80" \
  --rule="store.example/*=front:80"
```
The star at the end makes it `pathType: Prefix`, which covers everything below the path. Without it you would get `Exact`, and `/api/items` would end up at `front`. The quotes keep the shell away from the star.

### Check your work
The name `store.example` doesn't exist in DNS. Send the request to the Ingress controller, and put the name into the `Host` header:
```bash
sleep 5
kubectl exec client -n store -- wget -q -O - --header 'Host: store.example' http://traefik.kube-system/api/items; echo
kubectl exec client -n store -- wget -q -O - --header 'Host: store.example' http://traefik.kube-system/cart; echo
```
```output
api
front
```

### Good to know
- `Prefix` compares whole parts of a path. `/api` matches `/api/items`, but not `/apidocs`.

## Question 11: Run an agent on every node

A DaemonSet runs one Pod per node. The reserved node has a taint, which keeps Pods away unless they tolerate it. Your toleration has to repeat exactly what the taint says.

### Look at the taint
```bash
kubectl get nodes -o custom-columns='NAME:.metadata.name,TAINTS:.spec.taints[*].key'
```

### Create the DaemonSet
There is no `kubectl create daemonset`. Generate a Deployment with `--dry-run=client -o yaml`, change the kind, and remove `replicas` and `strategy`. That is faster than typing everything.
```bash
kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: DaemonSet
metadata:
  name: node-agent
  namespace: agents
spec:
  selector:
    matchLabels:
      app: node-agent
  template:
    metadata:
      labels:
        app: node-agent
    spec:
      tolerations:
      - key: dedicated
        operator: Equal
        value: database
        effect: NoSchedule
      containers:
      - name: agent
        image: busybox:1.36
        command: ["sleep", "86400"]
EOF
```
A toleration with only `operator: Exists` and no key would tolerate every taint. That is what you often see in examples, and it's what the question forbids.

### Check your work
```bash
kubectl rollout status daemonset node-agent -n agents --timeout=120s
kubectl get pods -n agents -o wide
kubectl get nodes
```
There are as many Pods as nodes, each on a different one.

## Question 12: Rescue the data of a deleted claim

`Released` means: the claim is gone, but the volume still remembers it. Kubernetes keeps this entry on purpose, so that nobody gets the data of someone else by accident. To use the volume again, you have to delete the entry.

### Remove the old reference
```bash
kubectl get pv billing-data -o jsonpath='{.spec.claimRef.name}{"\n"}'
kubectl patch pv billing-data --type=json -p '[{"op":"remove","path":"/spec/claimRef"}]'
kubectl get pv billing-data
```
The field is called `claimRef`, and it still names `billing-old`. With `kubectl edit pv billing-data` you can also just delete the whole block. After that, the status is `Available`.

### Create the new claim
```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: billing
  namespace: billing
spec:
  accessModes:
  - ReadWriteOnce
  storageClassName: manual
  volumeName: billing-data
  resources:
    requests:
      storage: 1Gi
EOF
```
`volumeName` makes sure that the claim gets this volume and not any other one that fits.

### Check your work
```bash
kubectl wait pvc billing -n billing --for=jsonpath='{.status.phase}'=Bound --timeout=60s
kubectl get pv billing-data
```
The volume is `Bound`, and its claim is now `billing/billing`.

### Good to know
- This only works because the reclaim policy is `Retain`. With `Delete`, the volume would have disappeared together with the claim.

## Question 13: Undo a failed release

A Deployment keeps its old versions as ReplicaSets with 0 Pods. Going back means scaling the previous one up again, and `kubectl rollout undo` does that for you. You don't even have to know what was wrong.

### Go back
```bash
kubectl get pods -n release
kubectl rollout undo deployment portal -n release
```
The new Pod was stuck in `ImagePullBackOff`. The old ones kept running all the time, because a rolling update only removes them once the new ones are ready.

### Set the rules for updates
```bash
kubectl patch deployment portal -n release -p '{"spec":{"strategy":{"rollingUpdate":{"maxSurge":1,"maxUnavailable":0}}}}'
```
`maxSurge` is the number of extra Pods, `maxUnavailable` the number that may be missing. Both can't be 0, or an update couldn't start at all.

### Check your work
```bash
kubectl rollout status deployment portal -n release --timeout=120s
kubectl describe deployment portal -n release | grep -E 'Image|Strategy|Replicas:'
```
The image is `nginx:1.27-alpine`, and the strategy line says `0 max unavailable, 1 max surge`.

### Good to know
- `kubectl rollout history deployment portal -n release` lists all versions. With `--to-revision` you can go back further than one step.

## Question 14: Keep a volume when its claim is deleted

The setting is called reclaim policy, and it exists in two places. The StorageClass only passes it on to **new** volumes. For a volume that exists already, you have to change the PersistentVolume itself.

### Change the existing volume
```bash
VOLUME=$(kubectl get pvc books -n accounts -o jsonpath='{.spec.volumeName}')
kubectl patch pv "$VOLUME" -p '{"spec":{"persistentVolumeReclaimPolicy":"Retain"}}'
```
The volume has a long generated name, and the claim knows it. The Pod doesn't notice anything.

### Create the StorageClass
```bash
kubectl get storageclass local-path
kubectl apply -f - <<'EOF'
apiVersion: storage.k8s.io/v1
kind: StorageClass
metadata:
  name: keep
provisioner: rancher.io/local-path
reclaimPolicy: Retain
volumeBindingMode: WaitForFirstConsumer
EOF
```
The first command shows the provisioner and the binding mode to copy. If you copy the whole class with `-o yaml` instead, remove the annotation `is-default-class`, or you end up with two default classes.

### Check your work
```bash
kubectl get pv
kubectl get storageclass
kubectl get pod bookkeeper -n accounts
```
The volume of `accounts/books` shows `Retain`, and only `local-path` has `(default)` behind its name.

## Question 15: Bind a claim to an existing volume

A volume and a claim only get together if class, access mode and size fit. Put them next to each other and compare.

### Compare the two
```bash
kubectl get pv archive-disk
kubectl get pvc records -n archive -o yaml | grep -A 8 '^spec:'
```
The class is the same, `manual`. But the claim asks for `5Gi` and the volume has `2Gi`. The claim also wants `ReadWriteMany`, and the volume only offers `ReadWriteOnce`. Both have to be corrected.

### Replace the claim
These fields can't be changed on an existing claim. So delete it and create it again with the same name:
```bash
kubectl delete pvc records -n archive
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: records
  namespace: archive
spec:
  accessModes:
  - ReadWriteOnce
  storageClassName: manual
  volumeName: archive-disk
  resources:
    requests:
      storage: 2Gi
EOF
```
There is no data to lose, because the claim was never bound. The Deployment only knows the name of the claim and finds the new one by itself.

### Check your work
```bash
kubectl rollout status deployment records -n archive --timeout=120s
kubectl get pvc -n archive
```
The claim is `Bound` to `archive-disk`, and the Pod is running.

### Good to know
- A claim may ask for less than the volume has, but never for more. `1Gi` would work too.

## Question 16: Scale up quickly and down slowly

`kubectl autoscale` can do the first point. The rule for scaling down is in `spec.behavior`, and there is no flag for that, so you need a manifest.

### Create the autoscaler
`kubectl explain hpa.spec.behavior.scaleDown --recursive` shows the names of the fields if you don't know them by heart.
```bash
kubectl apply -f - <<'EOF'
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata:
  name: tickets
  namespace: tickets
spec:
  scaleTargetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: tickets
  minReplicas: 2
  maxReplicas: 6
  metrics:
  - type: Resource
    resource:
      name: cpu
      target:
        type: Utilization
        averageUtilization: 60
  behavior:
    scaleDown:
      stabilizationWindowSeconds: 600
      policies:
      - type: Pods
        value: 1
        periodSeconds: 60
EOF
```
- `stabilizationWindowSeconds` is the "after the load has been low for 10 minutes". The autoscaler looks back over this time and uses the highest number of Pods it wanted in it.
- The policy reads as "at most 1 Pod in 60 seconds".
- There is no `scaleUp`, so the defaults for scaling up stay in place.

### Check your work
```bash
kubectl describe hpa tickets -n tickets
```
In the section `Behavior`, look for `Stabilization Window: 600 seconds` and `Type: Pods  Value: 1  Period: 60 seconds` below `Scale Down`.

## Question 17: Repair an autoscaler that does nothing

An autoscaler writes down why it doesn't work. But it stops at the first problem, so you only see the second one after you have repaired the first.

### Find the first cause
```bash
kubectl describe hpa thumbnails -n media | tail -n 15
```
`FailedGetScale` says that a Deployment `thumbnail` wasn't found. The real one is called `thumbnails`, with an `s`.

### Correct the target
```bash
kubectl patch hpa thumbnails -n media -p '{"spec":{"scaleTargetRef":{"name":"thumbnails"}}}'
sleep 20
kubectl describe hpa thumbnails -n media | tail -n 15
```
Now you may see the second cause: `missing request for cpu`. The target is 70 **percent**, and percent of what? Of the CPU request. The container has none, so there is nothing to calculate with.

### Add the CPU request
```bash
kubectl set resources deployment thumbnails --requests=cpu=50m -n media
kubectl rollout status deployment thumbnails -n media --timeout=120s
```

### Check your work
The metrics server needs a moment to measure the new Pods:
```bash
kubectl wait hpa thumbnails -n media --for=condition=ScalingActive --timeout=180s
kubectl get hpa thumbnails -n media
```
`TARGETS` shows a real percentage instead of `<unknown>`, and there are 2 replicas.

### Good to know
- `<unknown>` for the first minute is normal. If it stays, look for a missing CPU request first.

## Question 18: Forward a zone to another DNS server

CoreDNS is configured with blocks, one for each zone. The block `.:53` takes care of everything. A second block for `corp.example` takes over all names below it, and the rest stays as it is.

### Find the address of the company's DNS server
```bash
ADDRESS=$(kubectl get service corp-dns -n corp -o jsonpath='{.spec.clusterIP}')
echo "$ADDRESS"
```
You need the IP address. CoreDNS can't look up the name of the Service, because it would have to ask itself.

### Add the block
In the exam you would open `kubectl edit configmap coredns -n kube-system` and add these lines below the closing bracket of the first block, with your address in the last line:
```yaml
data:
  Corefile: |
    .:53 {
        ...
    }
    corp.example:53 {
        errors
        cache 30
        forward . 10.43.0.99
    }
```
The same without an editor:
```bash
kubectl get configmap coredns -n kube-system -o json \
  | jq --arg address "$ADDRESS" '.data.Corefile += "\ncorp.example:53 {\n    errors\n    cache 30\n    forward . \($address)\n}\n"' \
  | kubectl apply -f -
```
The dot after `forward` means "all names in this zone". Leave the first block alone, otherwise you break the DNS of the whole cluster.

### Load the new configuration
```bash
kubectl rollout restart deployment coredns -n kube-system
kubectl rollout status deployment coredns -n kube-system --timeout=120s
```

### Check your work
```bash
kubectl exec probe -n corp -- nslookup intranet.corp.example
kubectl exec probe -n corp -- nslookup kubernetes.default.svc.cluster.local
```
The first name leads to `10.20.30.40`. The second proves that the names of the cluster still work.

### Good to know
- If CoreDNS doesn't start after your change, `kubectl logs deployment/coredns -n kube-system` names the line with the mistake.

## Question 19: Give a server outside the cluster a Service name

Normally a Service finds its Pods with a selector, and Kubernetes writes their addresses into an EndpointSlice. Here is no Pod to select. So you leave out the selector and write the EndpointSlice yourself.

### Create both objects
```bash
ADDRESS=$(cat /tmp/exam/database/address.txt)
kubectl apply -f - <<EOF
apiVersion: v1
kind: Service
metadata:
  name: legacy-db
  namespace: orders
spec:
  ports:
  - name: db
    port: 5432
    targetPort: 8900
---
apiVersion: discovery.k8s.io/v1
kind: EndpointSlice
metadata:
  name: legacy-db-1
  namespace: orders
  labels:
    kubernetes.io/service-name: legacy-db
addressType: IPv4
ports:
- name: db
  port: 8900
endpoints:
- addresses: ["$ADDRESS"]
EOF
```
Two details hold it together:
- The label `kubernetes.io/service-name` says which Service the addresses belong to. The name of the EndpointSlice doesn't matter.
- The port has the same **name** in both objects, `db`. If the names differ, the Service has no usable endpoint.

The number that counts for the connection is the `8900` in the EndpointSlice, because that's where the database listens.

### Check your work
```bash
sleep 3
kubectl get endpointslices -n orders
kubectl exec client -n orders -- wget -T 3 -qO- http://legacy-db:5432
```
```output
...
legacy database ok
```

### Good to know
- When the database moves into the cluster one day, you give the Service a selector and delete your EndpointSlice. The applications don't notice.

## Question 20: Give every Pod of a StatefulSet its own name

The names of the Pods come from a **headless** Service, one without a cluster IP. A StatefulSet says in `serviceName` which one it is, but it doesn't create it. So first find out which name it expects.

### Find out what is missing
```bash
kubectl get statefulset members -n raft -o jsonpath='{.spec.serviceName}{"\n"}'
kubectl get services -n raft
kubectl get pods -n raft --show-labels
```
The StatefulSet expects a Service `peers`, and there is only `members`. The label for the selector is `app=members`.

### Create the headless Service
```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Service
metadata:
  name: peers
  namespace: raft
spec:
  clusterIP: None
  publishNotReadyAddresses: true
  selector:
    app: members
  ports:
  - name: http
    port: 80
EOF
```
`clusterIP: None` makes it headless: DNS then answers with the addresses of the Pods. `publishNotReadyAddresses` also lists Pods that aren't ready. Without it, Pods that need each other to start would wait for each other forever.

### Check your work
```bash
sleep 10
kubectl exec probe -n raft -- nslookup members-1.peers.raft.svc.cluster.local
kubectl get pod members-1 -n raft -o wide
```
Both show the same address. If the name isn't found, wait a few seconds: the DNS server remembers failed lookups for a moment.

### Good to know
- The full name is always `<pod>.<service>.<namespace>.svc.cluster.local`.

## Question 21: Find out why every third request fails

"Every third" is the clue. The Service spreads its requests over all its endpoints. If one of three doesn't answer, exactly every third request fails.

### Count the endpoints
```bash
kubectl get endpoints cart -n storefront
kubectl get pods -n storefront -o wide --show-labels
```
The Service has three addresses, but the Deployment `cart` only has two Pods. The third address belongs to `cart-import`. It also has the label `app=cart`, but no web server is running in it.

### Make the selector more precise
The Pods differ in the label `part`:
```bash
kubectl set selector service cart app=cart,part=web -n storefront
```
A Pod now needs both labels. The command replaces the whole selector, so write down both.

### Check your work
```bash
sleep 3
kubectl get endpoints cart -n storefront
kubectl exec client -n storefront -- sh -c 'for i in 1 2 3 4 5 6; do wget -T 2 -qO /dev/null http://cart && echo ok; done'
```
Two addresses, and six times `ok`.

### Good to know
- Errors that come and go often have this cause: one of several endpoints is different from the others.

## Question 22: Repair an Ingress that answers with errors

Follow the way of a request, and check at each station if the names and numbers fit: class, host, path, Service, port.

### Compare the Ingress with the cluster
```bash
kubectl get ingressclass
kubectl get service blog -n blog
kubectl get ingress blog -n blog -o yaml | grep -A 20 '^spec:'
```
Three things don't fit:
- The class is `nginx`, but this cluster only has `traefik`. No controller feels responsible for this Ingress, and that's why nothing works at all.
- The backend is port `80`. The Service listens on `8080`. An Ingress talks to the port of the Service, not to the one of the container.
- `pathType: Exact` only matches `/` itself. For `/50x.html` you need `Prefix`.

### Correct all three
```bash
kubectl apply -f - <<'EOF'
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: blog
  namespace: blog
spec:
  ingressClassName: traefik
  rules:
  - host: blog.example
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: blog
            port:
              number: 8080
EOF
```

### Check your work
```bash
sleep 5
kubectl exec client -n blog -- wget -T 3 -qO- --header 'Host: blog.example' http://traefik.kube-system/ | grep title
kubectl exec client -n blog -- wget -T 3 -qO- --header 'Host: blog.example' http://traefik.kube-system/50x.html | grep title
```
```output
<title>Welcome to nginx!</title>
<title>Error</title>
```
The second page is called "Error", but it is the right one. It comes with nginx.

## Question 23: Close a gap in a NetworkPolicy

The test tells you a lot: `wiki` has the right namespace and the wrong label, `job` has the right label and the wrong namespace. Each fulfils only one condition, and gets in. So the policy says "or" where it should say "and".

### Look at the rule
```bash
kubectl get networkpolicy db -n payroll -o yaml | grep -A 20 '^spec:'
```
Below `from` there are two dashes, one for each selector. Those are two separate entries, and one of them is enough. Besides, `ports` is missing, so every port is open.

### Correct the policy
```bash
kubectl apply -f - <<'EOF'
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: db
  namespace: payroll
spec:
  podSelector:
    matchLabels:
      app: db
  policyTypes:
  - Ingress
  ingress:
  - from:
    - namespaceSelector:
        matchLabels:
          team: finance
      podSelector:
        matchLabels:
          app: report
    ports:
    - protocol: TCP
      port: 5432
EOF
```
In an editor, you only delete the dash in front of `podSelector`, line it up with `namespaceSelector`, and add the port.

### Check your work
```bash
sleep 5
kubectl exec report -n finance -- wget -T 2 -qO- http://db.payroll:5432
kubectl exec wiki -n finance -- wget -T 2 -qO- http://db.payroll:5432 || echo "wiki: blocked"
kubectl exec job -n payroll -- wget -T 2 -qO- http://db.payroll:5432 || echo "job: blocked"
```
Only `report` gets the answer `salaries`.

### Good to know
- A `podSelector` without a `namespaceSelector` means Pods in the namespace of the policy. That's how `job` got in.

## Question 24: Move an Ingress to the Gateway API

An Ingress holds everything in one object. The [Gateway API](https://kubernetes.io/docs/concepts/services-networking/gateway/) splits it: the Gateway is the entrance with port, host and certificate, and the HTTPRoute says which path goes where. So read the Ingress and sort its parts into the two.

### Read the Ingress
```bash
kubectl describe ingress booking -n booking
```
Write down four things: the host `booking.example`, the Secret `booking-tls`, `/` to `web:80` and `/api` to `api:8080`.

### Create the Gateway
```bash
kubectl apply -f - <<'EOF'
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata:
  name: booking
  namespace: booking
spec:
  gatewayClassName: edge
  listeners:
  - name: https
    protocol: HTTPS
    port: 443
    hostname: booking.example
    tls:
      mode: Terminate
      certificateRefs:
      - name: booking-tls
EOF
```
`Terminate` means that the encryption ends at the Gateway. Behind it, plain HTTP goes on to the Pods, just as it was with the Ingress.

### Create the route and delete the Ingress
```bash
kubectl apply -f - <<'EOF'
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: booking
  namespace: booking
spec:
  parentRefs:
  - name: booking
  hostnames:
  - booking.example
  rules:
  - matches:
    - path:
        type: PathPrefix
        value: /api
    backendRefs:
    - name: api
      port: 8080
  - matches:
    - path:
        type: PathPrefix
        value: /
    backendRefs:
    - name: web
      port: 80
EOF
kubectl delete ingress booking -n booking
```
`parentRefs` attaches the route to the Gateway. The order of the rules doesn't matter, the longer path wins.

### Check your work
```bash
kubectl get gateway,httproute -n booking
kubectl get ingress -n booking
```
Both new objects are there, and no Ingress is left. The Gateway has no address, because no controller runs here.

### Good to know
- In real life, delete the Ingress only after requests through the Gateway work.

## Question 25: Send a few visitors to the new version

Two groups of visitors, so two rules. One matches the header, the other has no match and takes everybody else. In the second one, the weights split the traffic.

### Change the route
```bash
kubectl apply -f - <<'EOF'
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: player
  namespace: radio
spec:
  parentRefs:
  - name: radio
  hostnames:
  - radio.example
  rules:
  - matches:
    - headers:
      - name: X-Preview
        value: "yes"
    backendRefs:
    - name: player-next
      port: 80
  - backendRefs:
    - name: player
      port: 80
      weight: 95
    - name: player-next
      port: 80
      weight: 5
EOF
```
- `"yes"` needs quotes. In YAML, a bare `yes` can be read as `true`, and the field wants a text.
- A request with the header fits both rules. The rule with the more precise match wins, so it goes to `player-next`.
- Both rules are needed. If you put the header and the weights into one rule, everybody without the header would get nothing.

### Check your work
```bash
kubectl describe httproute player -n radio
```
Look at the two entries below `Rules`, and at `Hostnames` and `Parent Refs`, which are the same as before.

### Good to know
- Weights are not percentages, only the proportion counts. `19` and `1` would be the same, and they are accepted too.

## Question 26: Bring a shop back online

With four mistakes, go through it step by step: first get the Pods running, then check if they become ready, and look at the Services last. Each step shows you the next mistake.

### See which Pods have a problem
```bash
kubectl get pods -n shop
kubectl get events -n shop --field-selector type=Warning
```
- `shop-api` is in `ImagePullBackOff`. The tag is `1.27-alpin`, a letter is missing.
- `shop-web` is `Running`, but `0/1`. Its readiness probe asks port `8080`, and nginx listens on `80`.

### Repair the image and the probe
```bash
kubectl set image deployment shop-api api=nginx:1.27-alpine -n shop
kubectl patch deployment shop-web -n shop --patch '
spec:
  template:
    spec:
      containers:
      - name: web
        readinessProbe:
          httpGet:
            port: 80
'
sleep 10
kubectl get pods -n shop
```
`shop-web` recovers. `shop-api` now has a new problem, `CreateContainerConfigError`: the image is there, but the container can't be put together.

### Repair the reference to the Secret
```bash
kubectl get events -n shop --field-selector type=Warning | grep -i secret
kubectl describe secret shop-db -n shop
```
The event says that the key `pasword` can't be found. The Secret has a key `password`.
```bash
kubectl patch deployment shop-api -n shop --patch '
spec:
  template:
    spec:
      containers:
      - name: api
        env:
        - name: DB_PASSWORD
          valueFrom:
            secretKeyRef:
              name: shop-db
              key: password
'
```

### Repair the Service
All Pods run now, but `shop-api` still doesn't answer. Its Service sends requests to port `8081`, where nothing is listening:
```bash
kubectl get endpoints -n shop
kubectl patch service shop-api -n shop -p '{"spec":{"ports":[{"port":80,"targetPort":80}]}}'
```

### Check your work
```bash
kubectl rollout status deployment shop-api -n shop --timeout=120s
kubectl rollout status deployment shop-web -n shop --timeout=120s
sleep 3
kubectl exec client -n shop -- wget -T 2 -qO- http://shop-web | grep title
kubectl exec client -n shop -- wget -T 2 -qO- http://shop-api | grep title
```
"Welcome to nginx!" appears twice.

### Good to know
- `Running` only means that the process is alive. Look at the column `READY`, it tells you whether the Pod gets any traffic.

## Question 27: Find out why a Deployment has no Pods

A Deployment doesn't create Pods. It creates a ReplicaSet, and that one creates the Pods. If there isn't a single Pod, the ReplicaSet knows why.

### Ask the ReplicaSet
```bash
kubectl describe replicaset -n render | tail -n 5
kubectl describe quota -n render
```
The event says `failed quota: team-limit: must specify limits.memory ... requests.memory`. With such a quota in the namespace, every container has to say how much memory it wants. This one says nothing, so every Pod is refused.

### Divide the memory
The quota is `384Mi`. For three Pods, that's `128Mi` each:
```bash
kubectl set resources deployment render --requests=memory=128Mi --limits=memory=128Mi -n render
```

### Check your work
```bash
kubectl rollout status deployment render -n render --timeout=120s
kubectl describe quota -n render
```
Three Pods are ready, and the quota is used up completely, `384Mi` of `384Mi`.

### Good to know
- With a full quota, the next rolling update gets stuck, because there is no room for the extra Pod. Then you need `maxSurge: 0`, so that an old Pod makes room first.

## Question 28: Find a place for a Pending Pod

The scheduler gives a reason for every node it rejects. Read the whole sentence. Each part is about a different node.

### Read the decision of the scheduler
```bash
kubectl get pods -n cache -o wide
kubectl describe pods -n cache | grep FailedScheduling
kubectl get nodes -L memory -o wide
kubectl describe node k3d-cluster-agent-1 | grep Taints
```
Put together, it says:
- `k3d-cluster-server-0` doesn't have the label `memory=large`.
- `k3d-cluster-agent-0` already has a `cache` Pod, and two of them must not share a node.
- `k3d-cluster-agent-1` has the taint `reserved=database:NoSchedule`.

Only the last point can be solved, and the question gives you the permission: `cache` may use nodes that are reserved for databases. So the Pods need a toleration.

### Tolerate the taint
```bash
kubectl patch deployment cache -n cache --patch '
spec:
  template:
    spec:
      tolerations:
      - key: reserved
        operator: Equal
        value: database
        effect: NoSchedule
'
```

### Make room for the new Pods
```bash
kubectl scale deployment cache --replicas=0 -n cache
kubectl scale deployment cache --replicas=2 -n cache
```
Without this, the update gets stuck. A rolling update wants to start a new Pod before it stops the old one. But the old Pod occupies `k3d-cluster-agent-0`, and there is no third node to go to.

### Check your work
```bash
kubectl rollout status deployment cache -n cache --timeout=120s
kubectl get pods -n cache -o wide
```
Two Pods, one on each of the two agent nodes.

### Good to know
- A toleration only opens the door. It doesn't pull Pods to the node. That's still the job of the `nodeSelector`.

## Question 29: Find out who blocks new Pods

No Pods, so ask the ReplicaSet again. This time it isn't a quota. The API server asks another program for permission, and that program doesn't exist any more.

### Read the error
```bash
kubectl describe replicaset -n intake | tail -n 5
kubectl get validatingwebhookconfigurations
```
The event says `failed calling webhook "images.guard.example"`. A webhook is a check that the API server calls before it accepts an object. Its registration is still there, but its Service is gone. With `failurePolicy: Fail`, no answer counts as "no".

Look at the details before you delete anything. The second configuration belongs to `billing` and has to stay:
```bash
kubectl describe validatingwebhookconfiguration guard-image-check | grep -E 'Name:|Failure Policy|Namespace:'
```

### Remove the registration
```bash
kubectl delete validatingwebhookconfiguration guard-image-check
kubectl rollout restart deployment intake -n intake
```
The ReplicaSet would try again on its own, but it waits longer after every failure. The restart is faster.

### Check your work
```bash
kubectl rollout status deployment intake -n intake --timeout=120s
kubectl get validatingwebhookconfigurations
```
Two Pods are ready, and only `billing-labels` is left.

### Good to know
- There are also mutating webhooks, which change objects. If you find nothing here, look at `kubectl get mutatingwebhookconfigurations`.

## Question 30: Remove a namespace that will not go away

A namespace is deleted last, after everything in it. If it hangs in `Terminating`, there is still an object inside that can't be deleted. `kubectl get all` won't show it, because it only lists the common types.

### Find the object
```bash
kubectl get namespace old-project -o jsonpath='{range .status.conditions[*]}{.message}{"\n"}{end}'
kubectl get backupplans -n old-project -o yaml | grep -A 3 finalizers
```
The conditions name the type, `backupplans.vault.example`, and the finalizer `vault.example/remove-copies`. A finalizer is a note on an object: "don't delete before this is done". The operator should clean up and then remove the note. It has been uninstalled, so nobody ever does.

### Remove the finalizer
```bash
kubectl patch backupplan nightly -n old-project --type=merge -p '{"metadata":{"finalizers":null}}'
```
`--type=merge` is needed for objects of your own types. Mind the name: `weekly` in the namespace `vault` has the same finalizer and has to keep it.

### Check your work
```bash
kubectl wait namespace old-project --for=delete --timeout=60s
kubectl get namespaces
kubectl get backupplans -A
```
`old-project` is gone, `weekly` is still there.

### Good to know
- On the internet you find advice to remove the finalizer of the **namespace**. That makes it disappear, but the object stays behind in the database, and you can't reach it any more.
- A finalizer has a purpose. Here, it was about copies of a backup. In real life, check whether something has to be cleaned up by hand.

## Question 31: Find the Pod that uses the most memory

`kubectl top` shows the real usage, measured by the metrics server. With `--sort-by=memory`, the hungriest Pod is at the top.

### Measure
```bash
until [ "$(kubectl top pods -n workers --no-headers 2>/dev/null | wc -l)" -eq 4 ]; do sleep 5; done
kubectl top pods -n workers --sort-by=memory
```
The first line only waits until all four Pods have been measured. In the exam, you repeat the second command until it shows something.

One Pod needs around 90 MiB, the others less than 10.

### Write down the name and stop the Deployment
```bash
POD=$(kubectl top pods -n workers --sort-by=memory --no-headers | head -n 1 | awk '{print $1}')
echo "$POD" > /tmp/exam/workers/pod.txt
kubectl scale deployment "${POD%-*-*}" --replicas=0 -n workers
```
The name of the Deployment is the name of the Pod without the last two parts, and `${POD%-*-*}` cuts them off. If you do it by hand, just type the name.

### Check your work
```bash
cat /tmp/exam/workers/pod.txt
kubectl get deployments -n workers
```
One Deployment shows `0/0`, the other three `1/1`. Its name is the beginning of the name in the file.

### Good to know
- `kubectl top nodes` does the same for nodes. Both commands need the metrics server in the cluster.

## Question 32: Read the logs of a container that crashed

After a restart, `kubectl logs` shows the new run. The message of the crash was in the run before, and `--previous` brings it back.

### Find out which container crashed
```bash
kubectl get pod exporter -n exports \
  -o custom-columns='CONTAINER:.status.containerStatuses[*].name,RESTARTS:.status.containerStatuses[*].restartCount'
```
```output
CONTAINER      RESTARTS
app,uploader   0,1
```
It was `uploader`.

### Save both logs
```bash
kubectl logs exporter -n exports -c uploader --previous | tail -n 1 > /tmp/exam/exports/crash.txt
kubectl logs exporter -n exports -c app | grep WARN > /tmp/exam/exports/warnings.txt
```
With two containers in the Pod, `-c` says which one you mean.

### Check your work
```bash
cat /tmp/exam/exports/crash.txt
cat /tmp/exam/exports/warnings.txt
```
The first file has one line that begins with `FATAL`, the second one four lines with `WARN`.

### Good to know
- Kubernetes only keeps the log of the last run before the current one. After a second crash, the first message is gone.

## Question 33: Repair a kubeconfig file

A kubeconfig has three lists: clusters, users, and contexts, which connect one of each. `current-context` picks the context. Most mistakes are names that don't match, so read the file along these connections.

### Compare the names and the address
```bash
FILE=/tmp/exam/kubeconfig/ops.yaml
kubectl config view --kubeconfig=$FILE
kubectl config view --minify -o jsonpath='{.clusters[0].cluster.server}{"\n"}'
```
- `current-context` is `operations`, but the only context is called `ops`.
- The context `ops` wants the user `ops-user`. The list of users only has `ops-admin`.
- The server in the file has port `6444`. Your own kubeconfig, in the last line, uses a different port.

### Correct the three values
```bash
SERVER=$(kubectl config view --minify -o jsonpath='{.clusters[0].cluster.server}')
kubectl config use-context ops --kubeconfig=$FILE
kubectl config set-context ops --user=ops-admin --kubeconfig=$FILE
kubectl config set-cluster practice --server="$SERVER" --kubeconfig=$FILE
```
You can do all this in an editor too. `kubectl config` has the advantage that it can't break the indentation, and it leaves the certificates alone.

Don't forget `--kubeconfig=$FILE`. Without it, you would change your own file.

### Check your work
```bash
kubectl --kubeconfig=$FILE config get-contexts
kubectl --kubeconfig=$FILE get nodes
```
The context `ops` has a star, and you see the three nodes.

### Good to know
- The error message shows where to look. `context was not found` is about `current-context`. If kubectl suddenly asks for a user name, the user of the context doesn't exist. And `was refused` is about the address.

## Question 34: Renew the certificate that expires first

You have the key and the authority, so you can sign again. The trick is to keep the subject and the alternative names. `openssl` can turn the old certificate back into a signing request, and then you don't have to type them.

### Find the certificate
```bash
cd /tmp/exam/pki
for CERT in *.crt; do echo "$CERT $(openssl x509 -in $CERT -noout -enddate)"; done
```
One date is less than two weeks away. If you don't want to compare dates, let `-checkend` do it. It takes a number of seconds and fails when the certificate expires before that:
```bash
for CERT in *.crt; do
  openssl x509 -in $CERT -noout -checkend $((30 * 86400)) > /dev/null || echo $CERT > expires.txt
done
NAME=$(basename "$(cat expires.txt)" .crt)
echo $NAME
```

### Sign it again
```bash
openssl x509 -x509toreq -in $NAME.crt -signkey $NAME.key -copy_extensions copy -out $NAME.csr
openssl x509 -req -in $NAME.csr -CA ca.crt -CAkey ca.key -days 365 -copy_extensions copy -out $NAME.crt
```
The first line makes the request from the old certificate and its key. The second one signs it with the authority. `-copy_extensions copy` is needed both times. If you leave it out, the alternative names get lost, and clients that check the name of the server reject the certificate.

### Check your work
```bash
openssl x509 -in $NAME.crt -noout -subject -enddate -ext subjectAltName
openssl verify -CAfile ca.crt $NAME.crt
```
The certificate expires in a year, it has its three alternative names, and `verify` says `OK`.

### Good to know
- On a kubeadm cluster it's easier for the cluster's own certificates: `kubeadm certs check-expiration` lists them, and `kubeadm certs renew` renews them.

## Question 35: Undo a Helm upgrade and scale the release

Helm stores every revision of a release together with its values. You go back to the good one first. The upgrade after that has a trap: as soon as you set a value, Helm forgets the ones you set before.

### See what has changed
```bash
helm history webshop -n webshop
helm get values webshop -n webshop --revision 1
helm get values webshop -n webshop --revision 2
kubectl get pods -n webshop
```
Revision 2 has a typo in the image tag, `1.27-alpin`, and the `greeting` is missing. Helm still calls it `deployed`, because it only sends the objects to the cluster. It doesn't check whether the Pods start.

### Go back
```bash
helm rollback webshop 1 -n webshop
```
This creates revision 3 with the content of revision 1.

### Scale the release
```bash
helm upgrade webshop /tmp/exam/helm/webshop -n webshop --reuse-values --set replicas=3
```
`--reuse-values` keeps the values of the last revision and only changes the one after `--set`. If you use `--set` alone, all other values fall back to those in the chart. That is how the greeting got lost before.

### Check your work
```bash
kubectl rollout status deployment webshop -n webshop --timeout=120s
helm history webshop -n webshop
helm get values webshop -n webshop
```
There are three Pods, the history ends with a rollback and an upgrade, and the values still have the greeting and the tag `1.27-alpine`.

### Good to know
- `kubectl scale` would also give you three Pods, but Helm wouldn't know about it. The question rules it out for that reason.

## Question 36: Repair a Helm chart

`helm template` renders a chart without a cluster. It stops at the first mistake, so work in a circle: render, repair, render again. And read the result at the end, because not every mistake is an error.

### Look at the mistakes
```bash
helm template reports /tmp/exam/helm/reports || true
cat /tmp/exam/helm/reports/templates/deployment.yaml
cat /tmp/exam/helm/reports/templates/configmap.yaml
```
- **Resources:** the error is about the YAML of `deployment.yaml`. `indent 12` puts 12 spaces in front of every line, but the first line already has some. `nindent` starts with a line break, and `{{-` removes the spaces before it.
- **Image:** the template reads `.Values.image.name`, and `values.yaml` calls it `repository`. Helm doesn't complain, the value is just empty, and the image would be `:1.27-alpine`.
- **ConfigMap:** `PAGE_SIZE: 50` is a number, and a ConfigMap only takes text. The API server would refuse it. `quote` puts quotation marks around the value.

### Repair the templates
In an editor, these are three small changes. As commands:
```bash
cd /tmp/exam/helm/reports/templates
sed -i 's/{{ toYaml .Values.resources | indent 12 }}/{{- toYaml .Values.resources | nindent 12 }}/' deployment.yaml
sed -i 's/.Values.image.name/.Values.image.repository/' deployment.yaml
sed -i 's/{{ $value }}/{{ $value | quote }}/' configmap.yaml
helm template reports /tmp/exam/helm/reports
```
Read the output once: the image is `nginx:1.27-alpine`, the limits are indented below `resources`, and `PAGE_SIZE` is `"50"`.

### Install the chart
```bash
helm install reports /tmp/exam/helm/reports -n reports --set replicas=2
```

### Check your work
```bash
helm lint /tmp/exam/helm/reports
kubectl rollout status deployment reports -n reports --timeout=120s
kubectl get configmap reports -n reports -o jsonpath='{.data}{"\n"}'
```
`helm lint` reports 0 failed charts, both Pods are ready, and the ConfigMap has both settings.

### Good to know
- `toYaml ... | nindent` is the usual way to put a whole block from the values into a template. The number is the depth of the block.

## Question 37: Repair a Kustomize overlay

An overlay takes a base and changes it, without touching the original files. So it needs the right path to the base, and its patches have to name the right object. Both are wrong here.

### Find the mistakes
```bash
kubectl kustomize /tmp/exam/kustomize/overlays/production || true
cd /tmp/exam/kustomize
cat overlays/production/kustomization.yaml overlays/production/replicas.yaml
grep -A 1 metadata base/deployment.yaml
```
- `../base` starts in the folder `overlays/production`. From there, you have to go up **two** levels: `../../base`.
- The patch is for a Deployment `webserver`. In the base it is called `web`. Kustomize finds the target of a patch by its kind and name, so both have to match.

### Correct and extend the overlay
```bash
sed -i 's/name: webserver/name: web/' overlays/production/replicas.yaml
cat > overlays/production/kustomization.yaml <<'EOF'
namespace: web-production
resources:
- ../../base
patches:
- path: replicas.yaml
images:
- name: nginx
  newTag: 1.27-alpine
EOF
```
`name` under `images` is the image to look for, without its tag. Kustomize changes it wherever it appears.

### Look at the result, then apply it
```bash
kubectl kustomize overlays/production
kubectl apply -k overlays/production
```
`-k` instead of `-f` tells kubectl that this is a Kustomize folder.

### Check your work
```bash
kubectl rollout status deployment web -n web-production --timeout=120s
kubectl get deployment,service -n web-production -o wide
```
`3/3` Pods with the image `nginx:1.27-alpine`, and the Service `web` next to it.

## Question 38: Add your own resource type to the cluster

All the rules go into the schema: `required`, `enum`, `minimum`, `maximum` and `default`. The API server then checks every object by itself. Only the extra column is somewhere else.

### Create the definition
Start with the example from the [documentation](https://kubernetes.io/docs/tasks/extend-kubernetes/custom-resources/custom-resource-definitions/). Typing it from memory costs too much time.
```bash
kubectl apply -f - <<'EOF'
apiVersion: apiextensions.k8s.io/v1
kind: CustomResourceDefinition
metadata:
  name: greenhouses.farm.example
spec:
  group: farm.example
  scope: Namespaced
  names:
    kind: Greenhouse
    plural: greenhouses
    singular: greenhouse
    shortNames: ["gh"]
  versions:
  - name: v1
    served: true
    storage: true
    additionalPrinterColumns:
    - name: Crop
      type: string
      jsonPath: .spec.crop
    schema:
      openAPIV3Schema:
        type: object
        required: ["spec"]
        properties:
          spec:
            type: object
            required: ["crop"]
            properties:
              crop:
                type: string
                enum: ["tomato", "cucumber", "pepper"]
              temperature:
                type: integer
                minimum: 10
                maximum: 35
                default: 22
EOF
kubectl wait crd greenhouses.farm.example --for=condition=Established --timeout=60s
```
- The name of the definition has to be the plural and the group, joined by a dot.
- `required` stands next to `properties`, not inside. The outer one makes `spec` itself mandatory. Without it, somebody could leave out the whole `spec` and get around the crop.
- `integer` means whole numbers. `number` would also allow `20.5`.

### Create the greenhouse
```bash
kubectl apply -f - <<'EOF'
apiVersion: farm.example/v1
kind: Greenhouse
metadata:
  name: north
  namespace: farm
spec:
  crop: tomato
EOF
```

### Check your work
```bash
kubectl get gh -n farm
kubectl get gh north -n farm -o jsonpath='{.spec}{"\n"}'
```
```output
NAME    CROP
north   tomato
{"crop":"tomato","temperature":22}
```
You didn't set the temperature. The API server added it when it saved the object.

## Question 39: Give an operator the rights it needs

An operator is a normal Pod that talks to the API server with its ServiceAccount. When it isn't allowed to do something, the answer says exactly which verb, which resource and which API group are missing. Copy these into the ClusterRole.

### Read the first error
```bash
kubectl logs deployment/notes-operator -n notes-system --tail=3
kubectl describe clusterrole notes-operator
```
The message says that the operator cannot list the resource `notes` in the API group `office.example`. The ClusterRole allows `notes.notes.example`. The resource is right, the group is wrong.

### Correct the group
```bash
kubectl patch clusterrole notes-operator --type=json \
  -p '[{"op":"replace","path":"/rules/0/apiGroups","value":["office.example"]}]'
sleep 8
kubectl logs deployment/notes-operator -n notes-system --tail=3
```
Now it can read the Notes, and the next error appears: it cannot create `configmaps`. The API group in the message is `""`. That's the core group, where the oldest types like Pods and ConfigMaps are.

### Allow it to create ConfigMaps
```bash
kubectl patch clusterrole notes-operator --type=json \
  -p '[{"op":"add","path":"/rules/1/verbs/-","value":"create"}]'
```
The `-` at the end of the path means "append to the list". Only `create` is missing. If you give it `*`, the operator works too, but it could then delete all ConfigMaps in the cluster.

### Check your work
The operator tries again every few seconds, so give it a moment:
```bash
sleep 8
kubectl logs deployment/notes-operator -n notes-system --tail=3
kubectl get configmap note-welcome -n office
```
The log says `created ConfigMap note-welcome`.

### Good to know
- You don't have to restart the Pod. The API server checks the permissions with every request.

## Question 40: Back up etcd and restore a snapshot

etcd is the database where Kubernetes keeps all its objects. Two tools belong to it: `etcdctl` talks to a running server and needs certificates, `etcdutl` works with files. So you save with the first and restore with the second.

### Save the current state
```bash
cd /tmp/exam/etcd
etcdctl --endpoints=https://127.0.0.1:2379 \
  --cacert=pki/ca.crt --cert=pki/client.crt --key=pki/client.key \
  snapshot save backup.db
```
Learn these four options by heart. In the exam, you need them for every `etcdctl` command: the address, the certificate of the authority, and your own certificate with its key.

### Restore the older snapshot
```bash
etcdutl snapshot restore yesterday.db --data-dir restored
```
The directory must not exist yet. etcd keeps running during this, because a restore only writes files. Nothing has changed for the server so far.

### Let etcd use the new directory
```bash
sed -i 's#^DATA_DIR=.*#DATA_DIR=/tmp/exam/etcd/restored#' start-etcd.sh
./start-etcd.sh
```
This is the step that people forget. Without it, etcd goes on with the old data.

### Check your work
```bash
etcdutl snapshot status backup.db -w table
etcdctl --endpoints=https://127.0.0.1:2379 \
  --cacert=pki/ca.crt --cert=pki/client.crt --key=pki/client.key \
  get --prefix /
```
`/settings/currency` with the value `EUR` is back. The order `/orders/1002-today` is missing, and that's logical: it didn't exist yesterday. That's also why you saved the current state first.

### Good to know
- `etcdctl` also reads the options from variables like `ETCDCTL_CACERT`. But don't export them here. Together with the options in `start-etcd.sh`, they lead to an error, and the script reports that etcd did not start.
- On a kubeadm cluster, etcd runs as a static Pod. You find the paths of the certificates in `/etc/kubernetes/manifests/etcd.yaml`. After the restore, you change the `hostPath` of the volume `etcd-data` there, and the kubelet restarts etcd.

## Question 41: Update manifests from an older cluster

Kubernetes removes old API versions after a while. Often only the version changes. For the Ingress, the structure is different too, so there you have to look more closely.

### Ask for the current versions
```bash
kubectl api-resources | grep -E '^(cronjobs|poddisruptionbudgets|ingresses) '
kubectl explain ingress.spec.rules.http.paths --recursive
```
The versions are `batch/v1`, `policy/v1` and `networking.k8s.io/v1`. In the new Ingress, `serviceName` and `servicePort` have become a block `service` with `name` and `port`, and `pathType` is mandatory. "`/` and everything below it" is `Prefix`.

### Update the file
In the exam, change the lines in an editor. This is the whole file after the changes:
```bash
cat > /tmp/exam/manifests/intranet.yaml <<'EOF'
apiVersion: batch/v1
kind: CronJob
metadata:
  name: clean-up
  namespace: intranet
spec:
  schedule: "15 3 * * *"
  concurrencyPolicy: Forbid
  jobTemplate:
    spec:
      template:
        spec:
          restartPolicy: OnFailure
          containers:
          - name: clean-up
            image: busybox:1.36
            command: ["echo", "done"]
---
apiVersion: policy/v1
kind: PodDisruptionBudget
metadata:
  name: intranet
  namespace: intranet
spec:
  minAvailable: 1
  selector:
    matchLabels:
      app: intranet
---
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: intranet
  namespace: intranet
spec:
  ingressClassName: traefik
  rules:
  - host: intranet.example
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: intranet
            port:
              number: 80
EOF
kubectl apply -f /tmp/exam/manifests/intranet.yaml
```

### Check your work
```bash
kubectl get cronjob,pdb,ingress -n intranet
kubectl describe ingress intranet -n intranet | grep -A 4 Rules
```
All three objects exist, and the path `/` leads to `intranet:80`.

### Good to know
- With `--dry-run=server`, `kubectl apply` lets the API server check a file without changing anything. Good for finding such problems before an upgrade.

## Question 42: Run a job on a schedule with clear rules

Every number here is a field. The main thing is the level: rules about **when** something starts belong to the CronJob, rules about a **single run** belong to the Job inside it.

### Create the CronJob
Get the frame with `kubectl create cronjob send-invoices --image=busybox:1.36 --schedule="30 2 * * 1-5" --dry-run=client -o yaml`, then add the rest.
```bash
kubectl apply -f - <<'EOF'
apiVersion: batch/v1
kind: CronJob
metadata:
  name: send-invoices
  namespace: invoices
spec:
  schedule: "30 2 * * 1-5"
  timeZone: Europe/Berlin
  concurrencyPolicy: Forbid
  startingDeadlineSeconds: 600
  successfulJobsHistoryLimit: 2
  failedJobsHistoryLimit: 5
  jobTemplate:
    spec:
      backoffLimit: 1
      activeDeadlineSeconds: 900
      template:
        spec:
          restartPolicy: Never
          containers:
          - name: send-invoices
            image: busybox:1.36
            command: ["echo", "invoices sent"]
EOF
```
- The schedule starts with the **minute**, then comes the hour: `30 2`. The last field is the day of the week, `1-5` for Monday to Friday.
- `Forbid` skips a run while the last one is busy. `Replace` would stop the old one instead.
- `startingDeadlineSeconds` is how late a run may start. `activeDeadlineSeconds` is how long it may take.
- `backoffLimit: 1` allows one more attempt.

### Start a run now
```bash
kubectl create job send-invoices-now --from=cronjob/send-invoices -n invoices
kubectl wait job send-invoices-now -n invoices --for=condition=Complete --timeout=120s
```

### Check your work
```bash
kubectl get cronjob send-invoices -n invoices
kubectl logs job/send-invoices-now -n invoices
```
The CronJob shows the schedule and the time zone, and the log says `invoices sent`.

## Question 43: Try a new version on one Pod of a StatefulSet

The Pods of a StatefulSet have numbers, and an update can stop at a certain number. This border is called `partition`: only Pods with this number or a higher one get the new version.

### Set the border first
```bash
kubectl patch statefulset broker -n broker -p '{"spec":{"updateStrategy":{"type":"RollingUpdate","rollingUpdate":{"partition":2}}}}'
```
The Pods are 0, 1 and 2, so with `2` only the last one is updated. The order of the two steps matters. If you change the image first, the update begins at once, and with all Pods.

### Change the image
```bash
kubectl set image statefulset broker broker=nginx:1.27-alpine -n broker
kubectl rollout status statefulset broker -n broker --timeout=120s
```

### Check your work
```bash
kubectl get pods -n broker -o custom-columns='NAME:.metadata.name,IMAGE:.spec.containers[0].image'
```
```output
NAME       IMAGE
broker-0   nginx:1.26-alpine
broker-1   nginx:1.26-alpine
broker-2   nginx:1.27-alpine
```

### Good to know
- The border also holds when a Pod is deleted. If `broker-0` has to be created again, it comes back with the **old** version.
- When the test was successful, set `partition` to `0`, and the remaining Pods follow.

## Question 44: Start a helper before the application

A normal init container has to finish before the application starts, but the tunnel should keep running. With `restartPolicy: Always`, an init container becomes a sidecar: it starts first, and it stays.

### Add the sidecar
```bash
kubectl patch deployment client -n gateway-client --patch '
spec:
  template:
    spec:
      initContainers:
      - name: tunnel
        image: busybox:1.36
        restartPolicy: Always
        command: ["sh", "-c", "echo ready > /tmp/ready; exec sleep 86400"]
        startupProbe:
          exec:
            command: ["cat", "/tmp/ready"]
          periodSeconds: 1
'
```
- `restartPolicy` belongs to the **container** here. On the level of the Pod it would mean something else.
- The startup probe decides when the application may start. Without it, Kubernetes only waits until the tunnel has been started, not until it's ready.
- `periodSeconds: 1` is optional. The default is 10 seconds, and the application would wait that long for nothing.

### Check your work
```bash
kubectl rollout status deployment client -n gateway-client --timeout=120s
kubectl get pods -n gateway-client
```
The new Pod is `2/2`. A sidecar counts as a running container, while a normal init container doesn't appear in this number.

### Good to know
- A second entry under `containers` would run as well, but the application wouldn't wait for it to be ready.

## Question 45: Place Pods without the scheduler

`Pending` without a single event is rare, and it means something: no scheduler has even looked at the Pod. The normal one leaves a message when it finds no node. So look at which scheduler the Pod asks for.

### Find the cause
```bash
kubectl get pod report -n night -o jsonpath='{.spec.schedulerName}{"\n"}'
kubectl get pod report -n night -o yaml | grep -E -A 4 'labels:|command:|image:'
```
The Pod waits for `night-scheduler`, which doesn't exist. The second command shows what you need for the copy.

### Create the Pod again
The scheduler of an existing Pod can't be changed, so delete it. The new one doesn't name a scheduler and gets the default:
```bash
kubectl delete pod report -n night
kubectl run report --image=busybox:1.36 --labels=app=report,team=finance -n night --command -- sleep 86400
```
`--command` makes `sleep 86400` the `command` of the container. Without it, kubectl would write it to `args`, and the Pod wouldn't be the same any more.

### Place the second Pod yourself
```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: direct
  namespace: night
spec:
  nodeName: k3d-cluster-agent-1
  containers:
  - name: direct
    image: registry.k8s.io/pause:3.9
EOF
```
The result of a scheduler's work is a node in the field `nodeName`. If it's there already, no scheduler is needed, and the kubelet on this node starts the Pod.

### Check your work
```bash
kubectl wait pod report direct -n night --for=condition=Ready --timeout=120s
kubectl get pods -n night -o wide
kubectl get events -n night --field-selector reason=Scheduled
```
Both are running. The event `Scheduled` only exists for `report`, not for `direct`.

### Good to know
- For normal work, `nodeSelector` is the better tool. With `nodeName`, nobody checks whether the node has room, and taints of the type `NoSchedule` don't count either.

## Question 46: Look into a container without a shell

If a container has no tools, bring your own. `kubectl debug` adds a temporary container to the running Pod, without restarting it. With `--target`, it sees the processes of the other container, and through a process you can get to its files.

### Read the file from a second container
```bash
kubectl debug clock -n minimal --image=busybox:1.36 --target=clock --container=tools \
  -- cat /proc/1/root/state/session.txt
kubectl wait pod clock -n minimal --timeout=60s \
  --for=jsonpath='{.status.ephemeralContainerStatuses[0].state.terminated.reason}'=Completed
```
Process 1 is the main process of the container `clock`. Linux shows the files of every process below `/proc/<number>/root`, so `/proc/1/root/state/session.txt` is the file you want.

### Save the code
```bash
kubectl logs clock -n minimal -c tools > /tmp/exam/debug/code.txt
```

### Check your work
```bash
cat /tmp/exam/debug/code.txt
kubectl get pod clock -n minimal
```
The file has a code of 12 characters, and the Pod still has 0 restarts.

### Good to know
- To look around, use `kubectl debug -it` with `sh` at the end. In a shell, `ls /proc/1/root/` shows you all files of the other container.
- A temporary container can't be removed again. It disappears together with the Pod.

## Question 47: Write down facts about the cluster

All three values are in the YAML of the objects. With `-o jsonpath`, you print just what you need, and the shell does the sorting. `range` and `end` repeat a pattern for every element, and `{"\n"}` is a line break.

### Names and versions of the nodes
```bash
kubectl get nodes --sort-by=.metadata.name \
  -o jsonpath='{range .items[*]}{.metadata.name} {.status.nodeInfo.kubeletVersion}{"\n"}{end}' \
  > /tmp/exam/facts/nodes.txt
```

### Images in the namespace
```bash
kubectl get pods -n gallery \
  -o jsonpath='{range .items[*].spec.containers[*]}{.image}{"\n"}{end}' | sort -u \
  > /tmp/exam/facts/images.txt
```
`sort -u` sorts and removes the duplicates at the same time.

### The newest Pod
```bash
kubectl get pods -n gallery --sort-by=.metadata.creationTimestamp --no-headers \
  -o custom-columns=NAME:.metadata.name | tail -n 1 > /tmp/exam/facts/newest.txt
```
`--sort-by` puts the oldest first, so the newest is at the end.

### Check your work
```bash
head /tmp/exam/facts/*.txt
kubectl get pods -n gallery --sort-by=.metadata.creationTimestamp
```
Three nodes, three different images, and one name: that of the last Pod in the list.

### Good to know
- You don't know the path of a value? Print one object with `-o yaml` and search for the value there. The path is the way from the left edge down to it.

## Question 48: Switch all visitors to the new version at once

Both versions are running side by side, and the Service decides who gets the visitors. So you only have to change its selector. This is called a blue-green deployment.

### Switch the Service
```bash
kubectl get pods -n forum --show-labels
kubectl set selector service forum app=forum,color=green -n forum
```
The Pods differ in the label `color`. The command replaces the whole selector, so name both labels.

### Test, then stop the old version
```bash
sleep 3
kubectl exec client -n forum -- wget -qO- http://forum; echo
kubectl scale deployment forum-blue --replicas=0 -n forum
```
Keep this order. If you scaled down first, the visitors would find nobody for a moment.

### Check your work
```bash
kubectl get deployments -n forum
kubectl get endpoints forum -n forum
```
`forum-blue` is `0/0`, `forum-green` is `2/2`, and the Service has two addresses.

### Good to know
- For the way back, scale `forum-blue` up again, wait until it's ready, and set the selector to `color=blue`.

## Question 49: Let an application read its settings

A permission needs two objects: the Role says **what** is allowed, the RoleBinding says **who** gets it. The question tells you that there is a mistake in each. Compare them with what the application really uses.

### Look at both
```bash
kubectl logs deployment/flags -n flags --tail=2
kubectl describe role flags-reader -n flags
kubectl describe rolebinding flags-reader -n flags
kubectl get deployment flags -n flags -o jsonpath='{.spec.template.spec.serviceAccountName}{"\n"}'
```
- The Role is for `configmap`. In RBAC, resources always have their plural name, `configmaps`. Kubernetes doesn't warn you about it, the rule just never matches.
- The RoleBinding is for the ServiceAccount `flags` in the namespace `default`. The application runs in the namespace `flags` and uses the one there.

### Correct them
```bash
kubectl patch role flags-reader -n flags --type=json \
  -p '[{"op":"replace","path":"/rules/0/resources","value":["configmaps"]}]'
kubectl patch rolebinding flags-reader -n flags --type=json \
  -p '[{"op":"replace","path":"/subjects/0/namespace","value":"flags"}]'
```
With `kubectl edit`, it's one word in each. Leave `resourceNames` as it is. It limits the permission to this single ConfigMap.

### Check your work
```bash
kubectl auth can-i get configmap/flags-settings --as=system:serviceaccount:flags:flags -n flags
kubectl auth can-i get configmap/other-settings --as=system:serviceaccount:flags:flags -n flags
kubectl rollout status deployment flags -n flags --timeout=120s
```
`yes` for its own ConfigMap, `no` for the other one, and the Deployment is ready. The application tries again every few seconds, so you don't have to restart it.

## Question 50: Empty a node that refuses

`kubectl drain` asks before it removes a Pod, and a PodDisruptionBudget can say no. This budget wants 2 of 2 Pods available all the time, so not a single one may ever go. Even waiting wouldn't help.

### See what blocks
```bash
kubectl get pdb -A
kubectl get pods -n checkout -o wide
```
`ALLOWED DISRUPTIONS` is 0. Both Pods run on `k3d-cluster-agent-1`, the node you have to empty.

### Relax the budget and drain the node
```bash
kubectl patch pdb checkout -n checkout -p '{"spec":{"minAvailable":1}}'
kubectl drain k3d-cluster-agent-1 --ignore-daemonsets --delete-emptydir-data --timeout=180s
```
Now one Pod may go. `drain` removes the first one and then reports that it can't evict the second yet. That's no reason to stop it. It tries again every few seconds, and as soon as the first Pod is ready on another node, the second one follows.

### Check your work
```bash
kubectl rollout status deployment checkout -n checkout --timeout=120s
kubectl get nodes
kubectl get pods -n checkout -o wide
```
The node is `SchedulingDisabled`, and both Pods run somewhere else.

### Good to know
- `kubectl drain --disable-eviction` would ignore the budget. It deletes the Pods directly, and both could be gone at the same time.
- Leave the node closed. `kubectl uncordon` comes after the new hardware.

## Question 51: Offer an application on an external address

The type `LoadBalancer` is quickly done. The second requirement, the real address of the visitors, is a setting with the name `externalTrafficPolicy`.

### Create the Service
```bash
kubectl expose deployment kiosk --type=LoadBalancer --port=8090 --target-port=80 -n kiosk
kubectl patch service kiosk -n kiosk -p '{"spec":{"externalTrafficPolicy":"Local"}}'
```
The default is `Cluster`. Then a node may pass a request on to a Pod on another node, and it puts its own address in as the sender. With `Local`, the request stays on the node where it arrives, and the address of the visitor survives.

### Check your work
```bash
kubectl wait service kiosk -n kiosk --for=jsonpath='{.status.loadBalancer.ingress}' --timeout=90s
ADDRESS=$(kubectl get service kiosk -n kiosk -o jsonpath='{.status.loadBalancer.ingress[0].ip}')
sleep 3
kubectl exec client -n kiosk -- wget -T 3 -qO- http://$ADDRESS:8090 | grep title
```
```output
service/kiosk condition met
<title>Welcome to nginx!</title>
```

### Good to know
- The price of `Local`: a node without a Pod of this application drops the requests. A load balancer has to know which nodes have one.
- Without a load balancer in the cluster, the address stays `<pending>` forever. In the cloud, the provider brings one.

## Question 52: Give a slow application time to start

The liveness probe is right, it only comes too early. That's what the startup probe is for: as long as it hasn't succeeded, the other probes don't run.

### See what happens
```bash
kubectl describe pods -n slowstart | grep -E 'Liveness|Startup|Unhealthy|Killing'
```
The liveness probe asks every 5 seconds and gives up after 2 failures. So the container is killed after about 10 seconds, but it needs 20.

### Add the startup probe
```bash
kubectl patch deployment importer -n slowstart --patch '
spec:
  template:
    spec:
      containers:
      - name: importer
        startupProbe:
          httpGet:
            path: /health
            port: 8080
          periodSeconds: 5
          failureThreshold: 12
'
```
The time is `periodSeconds` times `failureThreshold`: 12 attempts, one every 5 seconds, are 60 seconds. This is a maximum. As soon as one attempt succeeds, the startup probe is done and the other probes take over.

### Check your work
```bash
kubectl rollout status deployment importer -n slowstart --timeout=120s
kubectl get pods -n slowstart
```
After about 20 to 30 seconds the Pod is `1/1`, with 0 restarts.

### Good to know
- An `initialDelaySeconds` of 60 on the liveness probe would also stop the restarts. But then a crash during the first minute wouldn't be noticed, even if the application was ready after 20 seconds.

## Question 53: Give one Pod its own DNS settings

The three settings are the three parts of the file `/etc/resolv.conf`: `nameserver`, `search` and `options`. In the Pod, they are in `dnsConfig`. For "only these", you also have to switch off the normal ones, with `dnsPolicy: None`.

### Create the Pod
```bash
ADDRESS=$(kubectl get service kube-dns -n kube-system -o jsonpath='{.spec.clusterIP}')
kubectl apply -f - <<EOF
apiVersion: v1
kind: Pod
metadata:
  name: resolver
  namespace: tools
spec:
  dnsPolicy: None
  dnsConfig:
    nameservers: ["$ADDRESS"]
    searches: ["tools.svc.cluster.local"]
    options:
    - name: ndots
      value: "2"
  containers:
  - name: resolver
    image: busybox:1.36
    command: ["sleep", "86400"]
EOF
```
The value of `ndots` needs quotes, because the field wants a text. If you leave out `dnsPolicy: None`, your settings are only added to the normal ones.

### Check your work
```bash
kubectl wait pod resolver -n tools --for=condition=Ready --timeout=120s
kubectl exec resolver -n tools -- cat /etc/resolv.conf
kubectl exec resolver -n tools -- nslookup hammer
```
The file has one name server, one search domain and `options ndots:2`. The lookup finds the Service.

### Good to know
- Names with fewer dots than `ndots` are tried with the search domains first. The normal value in a Pod is 5, so even `www.example.com` takes several useless lookups.

## Question 54: Replace one file without hiding the others

A volume that is mounted on a folder covers everything in it, like a sheet of paper on a table. The files of the image are still there, but nobody can see them. With `subPath`, you mount a single file instead of the whole folder.

### Change the mount
```bash
kubectl patch deployment landing -n landing --type=json -p '[
  {"op": "replace", "path": "/spec/template/spec/containers/0/volumeMounts/0",
   "value": {"name": "page", "mountPath": "/usr/share/nginx/html/index.html", "subPath": "index.html"}}
]'
```
`mountPath` is now the full path of the **file**, and `subPath` says which file from the volume belongs there. In an editor, you change one line and add one.

This has to be `--type=json`. A normal patch recognizes mounts by their path. It would take the new path for a second mount and keep the old one.

### Check your work
```bash
kubectl rollout status deployment landing -n landing --timeout=120s
sleep 3
kubectl exec client -n landing -- wget -T 2 -qO- http://landing/; echo
kubectl exec client -n landing -- wget -T 2 -qO- http://landing/50x.html | grep title
```
The first page says "Welcome to our new site". The second one has the title "Error", and that is what you want to see: it's the page `50x.html` from the image.

### Good to know
- Files mounted with `subPath` are not updated when the ConfigMap changes. You have to restart the Pods.

## Question 55: Open the nodes after maintenance

A node can be closed in two ways: with `cordon`, or with a taint. Don't expect the same thing on all three. Look at each node.

### See what closes each node
```bash
kubectl get nodes
kubectl get nodes -o custom-columns='NAME:.metadata.name,CLOSED:.spec.unschedulable,TAINTS:.spec.taints[*].key,EFFECT:.spec.taints[*].effect'
```
- `k3d-cluster-agent-0` is closed with `cordon`. You see it in the first list as `SchedulingDisabled`.
- `k3d-cluster-agent-1` and `k3d-cluster-server-0` have the taint `maintenance`. In the first list they look completely normal, and that's the trap.

### Open them
```bash
kubectl uncordon k3d-cluster-agent-0
kubectl taint nodes k3d-cluster-agent-1 k3d-cluster-server-0 maintenance-
```
The minus sign at the end removes a taint. With only the key, it removes the taint for all its effects.

### Check your work
```bash
kubectl get nodes -o custom-columns='NAME:.metadata.name,CLOSED:.spec.unschedulable,TAINTS:.spec.taints[*].key'
kubectl rollout status deployment harbor -n harbor --timeout=120s
```
`<none>` everywhere, and all three Pods are ready.

### Good to know
- `cordon` leaves a taint too, `node.kubernetes.io/unschedulable`. Don't remove that one by hand, `uncordon` takes care of it.

## Question 56: Find out what the cluster is built on

Two of the answers are in objects of the cluster. The third one is a file on a node, and there you need a small detour: a Pod that can see the files of the node.

### Runtime and storage
```bash
kubectl get node k3d-cluster-agent-0 -o jsonpath='{.status.nodeInfo.containerRuntimeVersion}{"\n"}' > /tmp/exam/parts/runtime.txt
kubectl get storageclass
kubectl get storageclass local-path -o jsonpath='{.provisioner}{"\n"}' > /tmp/exam/parts/storage.txt
```
`kubectl get storageclass` marks the default class with `(default)`. Here it is `local-path`.

### The network plugin
`kubectl debug node/...` starts a Pod on this node and mounts the node's files at `/host`:
```bash
kubectl debug node/k3d-cluster-agent-0 --image=busybox:1.36 \
  -- sh -c 'cat /host/var/lib/rancher/k3s/agent/etc/cni/net.d/*.conflist'
POD=$(kubectl get pods -o name | grep node-debugger | head -n 1)
kubectl wait "$POD" --for=jsonpath='{.status.phase}'=Succeeded --timeout=60s
kubectl logs "$POD"
```
The file has a list called `plugins`. The first entry has `"type": "flannel"`, and that is the answer. In the exam, `kubectl debug -it` with `sh` is more comfortable, because you can look around.
```bash
kubectl logs "$POD" | jq -r '.plugins[0].type' > /tmp/exam/parts/network.txt
kubectl delete "$POD"
```
`kubectl debug` doesn't clean up. Delete the Pod yourself.

### Check your work
```bash
head /tmp/exam/parts/*.txt
```
The runtime begins with `containerd://`, the network is `flannel`, and the storage is `rancher.io/local-path`.

### Good to know
- CNI is the standard for network plugins. The container runtime reads its configuration from this folder, so the file shows you what the node really uses.

## Question 57: Let a script sign in as a ServiceAccount

A kubeconfig needs a cluster, a user and a context. You take the cluster from your own file, the user gets a token instead of a certificate, and the context connects both and sets the namespace.

### Collect the parts
```bash
FILE=/tmp/exam/robot/report-bot.yaml
TOKEN=$(kubectl create token report-bot -n reporting --duration=8h)
SERVER=$(kubectl config view --minify -o jsonpath='{.clusters[0].cluster.server}')
kubectl config view --raw --minify --flatten \
  -o jsonpath='{.clusters[0].cluster.certificate-authority-data}' | base64 -d > /tmp/exam/robot/ca.crt
```
Without `--raw`, kubectl hides the certificate and prints `DATA+OMITTED` instead.

### Put the file together
```bash
kubectl config set-cluster practice --server="$SERVER" --certificate-authority=/tmp/exam/robot/ca.crt --embed-certs=true --kubeconfig=$FILE
kubectl config set-credentials report-bot --token="$TOKEN" --kubeconfig=$FILE
kubectl config set-context report-bot --cluster=practice --user=report-bot --namespace=reporting --kubeconfig=$FILE
kubectl config use-context report-bot --kubeconfig=$FILE
rm /tmp/exam/robot/ca.crt
```
- `--embed-certs` copies the certificate **into** the file. Otherwise, there would only be a path in it, and the file would be useless on another machine.
- `--namespace` in the context is the reason why the script doesn't need `-n`.
- Don't start with a copy of your own kubeconfig. Your administrator's key would still be in it.

### Check your work
```bash
kubectl --kubeconfig=$FILE auth whoami
kubectl --kubeconfig=$FILE get configmaps
```
You are `system:serviceaccount:reporting:report-bot`, and you see `report-settings`.

### Good to know
- After 8 hours the token is worthless, and the script needs a new one. That's intended. A file that gets lost doesn't stay dangerous for long.

## Question 58: Read what happened during the night

Events are objects like all others, so you can filter and sort them. Don't rely on the order you get without `--sort-by`. It isn't necessarily the order in which things happened.

### Write the script
```bash
cat > /tmp/exam/events/warnings.sh <<'EOF'
kubectl get events -n night-shift --field-selector type=Warning --sort-by=.lastTimestamp
EOF
bash /tmp/exam/events/warnings.sh
```
`--field-selector` picks the events, `--sort-by` puts the latest one at the bottom. The Pod with the missing volume has the reason `FailedMount`: `packer-6d9f`.

### Find the most frequent warning
The normal output doesn't show how often an event was counted. The field is called `count`:
```bash
kubectl get events -n night-shift --field-selector type=Warning --sort-by=.count \
  -o custom-columns='POD:.involvedObject.name,REASON:.reason,COUNT:.count'
```
The last line has the highest number: `sorter-58c7` with 187. If you leave out the filter, you find `loader-7b44` with 240, but that is a `Normal` event and no warning.

### Write down both names
```bash
echo packer-6d9f > /tmp/exam/events/volume.txt
echo sorter-58c7 > /tmp/exam/events/most.txt
```

### Check your work
```bash
bash /tmp/exam/events/warnings.sh
head /tmp/exam/events/*.txt
```
Four warnings, no line with `loader-7b44`, and `sorter-58c7` at the bottom.

## Question 59: Find out why a node does not come back

The log of the kubelet tells you which file it was looking for. The list of files tells you where it really is. You only have to compare the two.

### Read the errors
```bash
cd /tmp/exam/depot-3
grep ' E ' kubelet.log
grep -E 'ca.crt|containerd.sock' files.txt config.yaml
```
- First attempt: `/etc/kubernetes/ca.crt` doesn't exist. According to the list, the certificate is in `/etc/kubernetes/pki/ca.crt`.
- Later attempt: `/run/containerd.sock` doesn't exist. The real socket is `/run/containerd/containerd.sock`. Through this socket, the kubelet gives its orders to the container runtime.

The second error only appears because somebody had taken the first one out of the way for a test. If you only read the beginning of the log, you miss it.

### Correct both paths
```bash
sed -i 's#/etc/kubernetes/ca.crt#/etc/kubernetes/pki/ca.crt#' config.yaml
sed -i 's#unix:///run/containerd.sock#unix:///run/containerd/containerd.sock#' config.yaml
```
Keep the `unix://` in front of the path. The three slashes are correct, the third one belongs to the path.

### Check your work
```bash
grep -E 'clientCAFile|containerRuntimeEndpoint' config.yaml
```
```output
    clientCAFile: /etc/kubernetes/pki/ca.crt
containerRuntimeEndpoint: unix:///run/containerd/containerd.sock
```

### Good to know
- On a real node, `journalctl -u kubelet` shows the log, and the configuration is in `/var/lib/kubelet/config.yaml`. After the change, run `systemctl restart kubelet`.

## Question 60: Repair the manifest of the scheduler

Three attempts in the log, three mistakes. Each attempt gets a little further than the one before, so read them from top to bottom.

### Match the errors with the manifest
```bash
cd /tmp/exam/scheduler
cat attempts.log
grep -nE 'leader-elect|scheduler?\.conf|port:' kube-scheduler.yaml
```
- **First attempt:** `--leader-elect=yes` isn't valid. The option only knows `true` and `false`.
- **Second attempt:** the scheduler doesn't find `/etc/kubernetes/scheduler.conf`, although the file exists on the node. The volume mounts it as `schedule.conf`, without the `r`. The container only sees the name in `mountPath`.
- **Third attempt:** the scheduler runs and listens on port `10259`. The liveness probe asks port `10251`, gets no answer, and the kubelet restarts a healthy container.

### Correct the three lines
```bash
sed -i 's/--leader-elect=yes/--leader-elect=true/' kube-scheduler.yaml
sed -i 's#/etc/kubernetes/schedule\.conf#/etc/kubernetes/scheduler.conf#' kube-scheduler.yaml
sed -i 's/port: 10251/port: 10259/' kube-scheduler.yaml
```

### Check your work
```bash
grep -nE 'leader-elect|scheduler?\.conf|port:' kube-scheduler.yaml
kubectl annotate --local -f kube-scheduler.yaml checked=yes -o name
```
All paths say `scheduler.conf` now. The last command only reads the file. If it prints the name of the Pod, the YAML is still valid.

### Good to know
- On a real control plane node, you change the file in `/etc/kubernetes/manifests/`, and the kubelet restarts the Pod by itself.
- If the API server is down too, `kubectl` can't help you. `crictl ps -a` and `crictl logs` show the containers directly on the node.

## Question 61: Give a Service a second name with CoreDNS

CoreDNS can rewrite a question before it answers it. If `shop.internal` becomes the full name of the Service, the rest works as always. It takes a single line in the configuration of CoreDNS.

### Add the line
In the exam: `kubectl edit configmap coredns -n kube-system`. The line goes **into** the existing block, for example below `ready`:
```yaml
data:
  Corefile: |
    .:53 {
        errors
        health
        ready
        rewrite name shop.internal shop.dns-alias.svc.cluster.local
        ...
    }
```
The same without an editor:
```bash
kubectl get configmap coredns -n kube-system -o json \
  | jq '.data.Corefile |= sub("\n    ready\n"; "\n    ready\n    rewrite name shop.internal shop.dns-alias.svc.cluster.local\n")' \
  | kubectl apply -f -
```
Write the full name of the Service. Short names like `shop` only work in a Pod, because the Pod adds the rest itself before it asks. CoreDNS doesn't do that.

### Load the new configuration
```bash
kubectl rollout restart deployment coredns -n kube-system
kubectl rollout status deployment coredns -n kube-system --timeout=120s
```

### Check your work
```bash
kubectl exec probe -n dns-alias -- nslookup shop.internal
kubectl exec probe -n dns-alias -- wget -T 10 -qO- http://shop.internal | grep title
kubectl exec probe -n dns-alias -- nslookup kubernetes.default.svc.cluster.local
```
The new name leads to the cluster IP of `shop`, nginx answers, and the names of the cluster still work.

### Good to know
- An entry in `hostAliases` would do the same for a single Pod. The question asks for every Pod in the cluster, so it has to be the DNS server.
