# CKA Assessment Answers

## Question 1: Namespace and Pod Creation

The question talks about the namespace `app-team1` as if it were there, but it isn't. Create it first, then the Pod is a single command.

### Create the namespace
```bash
kubectl create namespace app-team1
```
Skip this and the next command fails with `namespaces "app-team1" not found`. Kubernetes never creates a namespace on its own.

### Create the Pod
```bash
kubectl run nginx-pod --image=nginx:1.19 --labels=run=nginx-pod -n app-team1
```
`kubectl run` creates one bare Pod, which is what you want here. `kubectl create deployment` would give you Pods with random name endings instead.

### Check your work
```bash
kubectl wait --for=condition=Ready pod/nginx-pod -n app-team1 --timeout=120s
kubectl get pod nginx-pod -n app-team1 --show-labels
```
```output
NAME        READY   STATUS    RESTARTS   AGE   LABELS
nginx-pod   1/1     Running   0          15s   run=nginx-pod
```
`Running` and `1/1` are what the question asks for. If you see `ErrImagePull`, look for a typo in the image name.

### Good to know
- `kubectl run` adds the label `run=<name of the Pod>` by itself, so you could leave out `--labels` here. Writing it down costs nothing and works for any other label too.

## Question 2: Static Pod Creation

A static Pod doesn't go through the API server. The kubelet, the agent that runs on every node, watches a folder and starts whatever Pod manifest it finds there. So the whole task is one file in the right place.

### Write the manifest into the folder of the kubelet
You don't have to type the YAML. `--dry-run=client` makes kubectl build the object without sending it, and `-o yaml` prints it:
```bash
mkdir -p /etc/kubernetes/manifests
kubectl run static-web --image=nginx:1.19 --port=80 --dry-run=client -o yaml > /etc/kubernetes/manifests/static-web.yaml
```
Don't run `kubectl apply` on this file. That would create a normal Pod, which the scheduler places on some node.

### Check your work
```bash
cat /etc/kubernetes/manifests/static-web.yaml
```
These are the lines that matter:
```yaml
apiVersion: v1
kind: Pod
metadata:
  name: static-web
spec:
  containers:
  - name: static-web
    image: nginx:1.19
    ports:
    - containerPort: 80
```

### Good to know
- The exam machine here is not a node of the cluster, so no kubelet reads this folder and no Pod shows up. The file is what counts. On a real node, `kubectl get pods` lists the Pod after a few seconds, with the name of the node at the end: `static-web-node01`.
- On an unfamiliar node, look up the folder before you use it: `staticPodPath` in `/var/lib/kubelet/config.yaml`.

## Question 3: Storage Setup

You need two objects. The StorageClass has no imperative command, so both come from a manifest. The claim points to the class by its name.

### Create the StorageClass
A StorageClass belongs to the whole cluster and has no namespace.
```bash
kubectl apply -f - <<'EOF'
apiVersion: storage.k8s.io/v1
kind: StorageClass
metadata:
  name: fast-storage
provisioner: kubernetes.io/no-provisioner
EOF
```
`provisioner` sits at the top level of the object. There is no `spec` in a StorageClass, which is easy to get wrong.

### Create the claim
```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: data-pvc
  namespace: storage
spec:
  storageClassName: fast-storage
  accessModes:
  - ReadWriteOnce
  resources:
    requests:
      storage: 1Gi
EOF
```
Without `storageClassName` the claim would get the default class of the cluster, `local-path`, and your answer would be wrong even though everything looks fine.

### Check your work
```bash
kubectl get storageclass fast-storage
kubectl get pvc data-pvc -n storage
```
The claim shows `fast-storage` as its class and stays `Pending`. That is correct here: `no-provisioner` means that nobody creates a volume automatically, and the question doesn't ask for a PersistentVolume.

### Good to know
- Both objects have short examples in the documentation, under [Storage Classes](https://kubernetes.io/docs/concepts/storage/storage-classes/) and [Persistent Volumes](https://kubernetes.io/docs/concepts/storage/persistent-volumes/). Copying from there is faster than typing.

## Question 4: Logging Setup

Containers in one Pod have separate filesystems. To let the second one read what the first one writes, both mount the same volume. An `emptyDir` is an empty folder that lives as long as the Pod.

### Create the Pod with both containers
Two containers can't be created with `kubectl run`, so write the manifest. The BusyBox container needs a loop, because a container that finishes its command stops, and both have to keep running.
```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: logger
  namespace: monitoring
spec:
  containers:
  - name: busybox
    image: busybox
    command:
    - sh
    - -c
    - while true; do echo "$(date) still alive" >> /var/log/app.log; sleep 5; done
    volumeMounts:
    - name: log-volume
      mountPath: /var/log
  - name: fluentd
    image: fluentd
    volumeMounts:
    - name: log-volume
      mountPath: /var/log
  volumes:
  - name: log-volume
    emptyDir: {}
EOF
```
The question doesn't name the containers. Call them `busybox` and `fluentd`, the checks look for these names.

### Check your work
Read the file from the other container. That proves the volume is really shared:
```bash
kubectl wait --for=condition=Ready pod/logger -n monitoring --timeout=180s
kubectl exec logger -n monitoring -c fluentd -- tail -n 3 /var/log/app.log
```
You should see a few lines with a date. `2/2` in `kubectl get pod logger -n monitoring` tells you that both containers run.

### Good to know
- If you see `1/2` with a growing number of restarts, one container has ended. `kubectl logs logger -n monitoring -c busybox` shows the output of just that one.
- Fluentd can read the file now, but its default configuration only waits for logs on a network port. To collect the file for real you would mount your own `fluent.conf` with a `tail` source. The question doesn't ask for that.

## Question 5: RBAC Setup

RBAC always has three parts: who (the ServiceAccount), what is allowed (the Role), and the connection between them (the RoleBinding). Each has its own `kubectl create` command, so you don't need any YAML.

### Create the ServiceAccount
```bash
kubectl create serviceaccount app-sa
```

### Allow reading Pods with a Role
```bash
kubectl create role pod-reader --verb=get,list --resource=pods
```
`get` reads one Pod by name, `list` returns all of them. They are separate permissions: with `get` alone, `kubectl get pods` is still refused.

### Bind the Role to the ServiceAccount
```bash
kubectl create rolebinding read-pods --role=pod-reader --serviceaccount=default:app-sa
```
The format is `namespace:name`. A ServiceAccount always belongs to a namespace, so you have to give it even for `default`.

### Check your work
Ask the API server directly what this account may do:
```bash
kubectl auth can-i list pods --as=system:serviceaccount:default:app-sa
kubectl auth can-i get pods --as=system:serviceaccount:default:app-sa
kubectl auth can-i delete pods --as=system:serviceaccount:default:app-sa
```
```output
yes
yes
no
```
The `no` matters as well: it shows that you didn't give away more than asked.

### Good to know
- A binding with a typo in the name of the account or the Role is created without any error. `kubectl auth can-i` is the quickest way to notice it.

## Question 6: Network Policy

As soon as a policy selects a Pod for incoming traffic, everything that the policy doesn't list is blocked. One policy with one allow rule therefore covers both parts of the question.

### Create the policy
There are two label selectors, and they are easy to mix up. `spec.podSelector` picks the Pods you protect (`role=db`). The one below `from` picks who may connect (`role=frontend`).
```bash
kubectl apply -f - <<'EOF'
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: db-policy
  namespace: networking
spec:
  podSelector:
    matchLabels:
      role: db
  policyTypes:
  - Ingress
  ingress:
  - from:
    - podSelector:
        matchLabels:
          role: frontend
    ports:
    - protocol: TCP
      port: 3306
EOF
```
`from` and `ports` belong to the same list entry, there is one dash in front of `from` and none in front of `ports`. With a second dash you would have two rules: "frontend on any port" and "anybody on port 3306".

### Check your work
`describe` translates the policy into sentences, which makes such a mistake visible:
```bash
kubectl describe networkpolicy db-policy -n networking
```
```output
  PodSelector:     role=db
  Allowing ingress traffic:
    To Port: 3306/TCP
    From:
      PodSelector: role=frontend
  Not affecting egress traffic
  Policy Types: Ingress
```
You want exactly one block below "Allowing ingress traffic", with the port and the Pods together.

### Good to know
- A `podSelector` below `from` only matches Pods in the namespace of the policy. For Pods in another namespace you add a `namespaceSelector`.

## Question 7: Deployment and Service

The Deployment and the Service are routine. The interesting part is the anti-affinity: it has to spread the Pods, but there are more replicas than nodes.

### Count the nodes
```bash
kubectl get nodes
```
There are two nodes and you need three replicas. A **required** rule ("never two of these Pods on one node") would leave the third Pod `Pending` forever. A **preferred** rule spreads the Pods as well as it can and still starts all three.

### Create the Deployment
`kubectl create deployment web-app --image=nginx:1.19 --replicas=3 --dry-run=client -o yaml` gives you everything except the `affinity` part.
```bash
kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web-app
spec:
  replicas: 3
  selector:
    matchLabels:
      app: web-app
  template:
    metadata:
      labels:
        app: web-app
    spec:
      affinity:
        podAntiAffinity:
          preferredDuringSchedulingIgnoredDuringExecution:
          - weight: 100
            podAffinityTerm:
              labelSelector:
                matchLabels:
                  app: web-app
              topologyKey: kubernetes.io/hostname
      containers:
      - name: nginx
        image: nginx:1.19
        ports:
        - containerPort: 80
EOF
```
The label selector points at the Pods of this same Deployment, so they avoid each other. `topologyKey: kubernetes.io/hostname` says that "apart" means on different nodes.

### Expose it with a NodePort Service
```bash
kubectl expose deployment web-app --name=web-service --type=NodePort --port=80
```
`expose` copies the selector from the Deployment, so there is no label to mistype.

### Check your work
```bash
kubectl rollout status deployment web-app --timeout=120s
kubectl get pods -l app=web-app -o wide
kubectl get service web-service
```
All three Pods are `Running`, and the `NODE` column shows both nodes. The Service has the type `NodePort` and the ports `80:3xxxx/TCP`, where the second number is chosen by Kubernetes.

### Good to know
- You don't have to remember the nesting of the affinity block. Search the documentation for "pod anti-affinity" and copy the example, or run `kubectl explain pod.spec.affinity.podAntiAffinity --recursive`.

## Question 8: Resource Management

A request is what the scheduler sets aside for the container, a limit is what the container can't exceed. Both go into the `resources` part of the container, not of the Pod.

### Create the Pod
`kubectl run` has no flag for resources any more, so you need a manifest. Get the frame from `kubectl run resource-pod --image=nginx -n monitoring --dry-run=client -o yaml` and fill in `resources`:
```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: resource-pod
  namespace: monitoring
spec:
  containers:
  - name: nginx
    image: nginx
    resources:
      requests:
        cpu: 100m
        memory: 128Mi
      limits:
        cpu: 200m
        memory: 256Mi
EOF
```
Mind the units. `100m` is a tenth of a CPU core. `Mi` is a mebibyte, and `128M` or `128m` would be something else.

### Check your work
```bash
kubectl wait --for=condition=Ready pod/resource-pod -n monitoring --timeout=120s
kubectl get pod resource-pod -n monitoring -o jsonpath='{.spec.containers[0].resources}{"\n"}'
```
```output
{"limits":{"cpu":"200m","memory":"256Mi"},"requests":{"cpu":"100m","memory":"128Mi"}}
```

### Good to know
- The two limits behave differently. A container that wants more CPU is slowed down, a container that uses more memory is killed (`OOMKilled`).
- `kubectl top pod resource-pod -n monitoring` shows the real usage. It takes about a minute until the first numbers of a new Pod are there.

## Question 9: ConfigMap and Pod

When you mount a ConfigMap as a volume, every key becomes a file and its value becomes the content. So `APP_COLOR` should appear as `/etc/config/APP_COLOR` with `blue` inside.

### Create the ConfigMap
```bash
kubectl create configmap app-config --from-literal=APP_COLOR=blue
```

### Mount it in the Pod
This takes two entries: `volumes` tells the Pod where the data comes from, `volumeMounts` tells the container where to put it. The name `config-volume` connects the two.
```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: config-pod
spec:
  containers:
  - name: nginx
    image: nginx
    volumeMounts:
    - name: config-volume
      mountPath: /etc/config
  volumes:
  - name: config-volume
    configMap:
      name: app-config
EOF
```

### Check your work
```bash
kubectl wait --for=condition=Ready pod/config-pod --timeout=120s
kubectl exec config-pod -- cat /etc/config/APP_COLOR
```
```output
blue
```
There is no line break at the end, so your prompt may appear right behind the word.

### Good to know
- If the Pod hangs in `ContainerCreating`, the name of the ConfigMap is probably wrong. `kubectl describe pod config-pod` then says `configmap "..." not found`.
- Mounting hides everything that the image had in that folder. `/etc/config` doesn't exist in the nginx image, but with a path like `/etc/nginx` you would break the container.

## Question 10: Health Checks

Both probes ask nginx for its start page. They look the same in YAML but have different effects: a failing liveness probe restarts the container, a failing readiness probe only takes the Pod out of its Services.

### Create the Pod with both probes
```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: health-check
spec:
  containers:
  - name: nginx
    image: nginx
    ports:
    - containerPort: 80
    livenessProbe:
      httpGet:
        path: /
        port: 80
      initialDelaySeconds: 5
    readinessProbe:
      httpGet:
        path: /
        port: 80
      initialDelaySeconds: 5
EOF
```
Write the first probe, copy it and change the name. `initialDelaySeconds` belongs next to `httpGet`, not inside it.

### Check your work
```bash
kubectl wait --for=condition=Ready pod/health-check --timeout=120s
kubectl get pod health-check
```
```output
NAME           READY   STATUS    RESTARTS   AGE
health-check   1/1     Running   0          20s
```
`1/1` means that the readiness probe succeeds. `0` restarts means that the liveness probe has nothing to complain about.

### Good to know
- The Pod stays at `0/1` for the first five seconds or a little longer. That is the initial delay, not an error.
- The setup also creates a ConfigMap `nginx-health-config`. You don't need it.
