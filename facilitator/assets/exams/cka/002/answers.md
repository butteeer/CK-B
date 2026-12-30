# CKA Exam Solutions

## Question 1: Dynamic PVC and Pod

"Dynamic" means that you don't create a PersistentVolume yourself. You write a claim that names a StorageClass, and the provisioner of that class creates the volume. The Pod then uses the claim, never the volume directly.

### Create the claim
```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: data-pvc
  namespace: storage-task
spec:
  storageClassName: standard
  accessModes:
  - ReadWriteOnce
  resources:
    requests:
      storage: 2Gi
EOF
```
The claim is `Pending` for now. The class `standard` has the binding mode `WaitForFirstConsumer`, so it waits for a Pod before it creates the volume. Go on, there is nothing to fix.

### Create the Pod that uses the claim
```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: data-pod
  namespace: storage-task
spec:
  containers:
  - name: nginx
    image: nginx
    volumeMounts:
    - name: data
      mountPath: /usr/share/nginx/html
  volumes:
  - name: data
    persistentVolumeClaim:
      claimName: data-pvc
EOF
```
The name `data` appears twice and has to be the same: once where the volume is defined, once where the container mounts it.

### Check your work
```bash
kubectl wait --for=condition=Ready pod/data-pod -n storage-task --timeout=180s
kubectl get pvc,pod -n storage-task
```
The claim is `Bound` now and the Pod is `Running`. If the Pod stays `Pending`, `kubectl describe pod data-pod -n storage-task` tells you which claim or class it is waiting for.

## Question 2: Storage Class Configuration

Whether a StorageClass is the default is decided by an annotation, not by a field. You set it to `true` on the new class and to `false` on the ones that have it now.

### See which classes are the default today
```bash
kubectl get storageclass
```
Two lines have `(default)` behind the name: `local-path`, which comes with the cluster, and `default-test`. Look at the whole list. If you only change the first one you notice, the last check fails.

### Take the mark away from the old ones
```bash
kubectl annotate storageclass local-path default-test storageclass.kubernetes.io/is-default-class=false --overwrite
```
The annotation is already there, so kubectl refuses to change it without `--overwrite`.

### Create the new default class
```bash
kubectl apply -f - <<'EOF'
apiVersion: storage.k8s.io/v1
kind: StorageClass
metadata:
  name: fast-local
  annotations:
    storageclass.kubernetes.io/is-default-class: "true"
provisioner: rancher.io/local-path
volumeBindingMode: WaitForFirstConsumer
EOF
```
Keep the quotes around `"true"`. Annotations are always text, and without quotes YAML makes a boolean of it, which the API server rejects.

### Check your work
```bash
kubectl get storageclass
```
Exactly one line has `(default)`, and it is `fast-local`.

### Good to know
- You find the long name of the annotation in the documentation under [Change the default StorageClass](https://kubernetes.io/docs/tasks/administer-cluster/change-default-storage-class/), or in the output of `kubectl get storageclass local-path -o yaml`.

## Question 3: Manual Storage Configuration

This time you create the volume by hand, and nothing should be provisioned. The trap is the claim: this cluster has a default StorageClass, and a claim that doesn't mention a class gets the default one. Then it never finds your volume.

### Create the PersistentVolume for one node
The directory exists on one node only, so the volume carries a node affinity.
```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: PersistentVolume
metadata:
  name: manual-pv
spec:
  capacity:
    storage: 1Gi
  accessModes:
  - ReadWriteOnce
  hostPath:
    path: /mnt/data
  nodeAffinity:
    required:
      nodeSelectorTerms:
      - matchExpressions:
        - key: kubernetes.io/hostname
          operator: In
          values:
          - k3d-cluster-agent-0
EOF
```

### Create a claim that binds to exactly this volume
```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: manual-pvc
  namespace: manual-storage
spec:
  storageClassName: ""
  volumeName: manual-pv
  accessModes:
  - ReadWriteOnce
  resources:
    requests:
      storage: 1Gi
EOF
```
An empty `storageClassName` means "no class, please", and that is not the same as leaving the line out. `volumeName` makes sure that the claim takes your volume and not another one that happens to fit.

### Create the Pod
```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: manual-pod
  namespace: manual-storage
spec:
  containers:
  - name: busybox
    image: busybox
    command: ["sleep", "3600"]
    volumeMounts:
    - name: data
      mountPath: /data
  volumes:
  - name: data
    persistentVolumeClaim:
      claimName: manual-pvc
EOF
```
You don't have to tell the Pod where to run. The scheduler sees the node affinity of the volume and picks the right node.

### Check your work
```bash
kubectl wait --for=condition=Ready pod/manual-pod -n manual-storage --timeout=120s
kubectl get pv manual-pv
kubectl get pod manual-pod -n manual-storage -o wide
```
The volume is `Bound` to `manual-storage/manual-pvc`, and the Pod runs on `k3d-cluster-agent-0`.

### Good to know
- Most of a claim can't be changed later. If yours is stuck because you forgot `storageClassName`, delete it and create it again.

## Question 4: Deployment with HPA

A HorizontalPodAutoscaler measures CPU usage as a percentage of the CPU **request**. That's why the Deployment needs requests first. Without them the autoscaler can't calculate anything.

### Create the Deployment with its resources
Two commands are faster than writing the YAML:
```bash
kubectl create deployment scaling-app --image=nginx --replicas=2 -n scaling
kubectl set resources deployment scaling-app -n scaling --requests=cpu=200m,memory=256Mi --limits=cpu=500m,memory=512Mi
```

### Create the autoscaler
The question asks for `autoscaling/v1`, where the CPU target is one simple field:
```bash
kubectl apply -f - <<'EOF'
apiVersion: autoscaling/v1
kind: HorizontalPodAutoscaler
metadata:
  name: scaling-app
  namespace: scaling
spec:
  scaleTargetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: scaling-app
  minReplicas: 2
  maxReplicas: 5
  targetCPUUtilizationPercentage: 70
EOF
```
The question doesn't mention a name. The name of the Deployment is a good choice, because you see at once what belongs together.

### Check your work
```bash
kubectl rollout status deployment scaling-app -n scaling --timeout=120s
kubectl get hpa scaling-app -n scaling
```
The minimum is 2, the maximum 5 and the target 70%. The current value can be `<unknown>` for a minute or so, until the first measurements arrive.

### Good to know
- `kubectl autoscale deployment scaling-app --min=2 --max=5 --cpu-percent=70 -n scaling` creates the same autoscaler in one line and is accepted too. Newer versions of kubectl prefer `--cpu=70%` for the last flag and print a warning.
- If `<unknown>` doesn't go away, look at the requests of the Deployment first.

## Question 5: Node Affinity Configuration

Node affinity compares the labels of the nodes with a rule in the Pod. Every node has the label `kubernetes.io/hostname` from the start, so that's the one to match. The label `disk=ssd` is a separate task.

### Label the node
```bash
kubectl label node k3d-cluster-agent-1 disk=ssd
```

### Create the Deployment
Start from `kubectl create deployment app-scheduling --image=nginx --replicas=3 -n scheduling --dry-run=client -o yaml` and add `affinity`:
```bash
kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: app-scheduling
  namespace: scheduling
spec:
  replicas: 3
  selector:
    matchLabels:
      app: app-scheduling
  template:
    metadata:
      labels:
        app: app-scheduling
    spec:
      affinity:
        nodeAffinity:
          requiredDuringSchedulingIgnoredDuringExecution:
            nodeSelectorTerms:
            - matchExpressions:
              - key: kubernetes.io/hostname
                operator: In
                values:
                - k3d-cluster-agent-1
      containers:
      - name: nginx
        image: nginx
EOF
```
A rule for `disk=ssd` would work too, as long as no other node has this label. The hostname is what the question asks for.

### Check your work
```bash
kubectl rollout status deployment app-scheduling -n scheduling --timeout=120s
kubectl get pods -n scheduling -l app=app-scheduling -o wide
```
All three Pods show `k3d-cluster-agent-1` in the column `NODE`.

### Good to know
- If the Pods stay `Pending`, `kubectl describe pod` says something like `didn't match Pod's node affinity/selector`. Then compare the rule with `kubectl get nodes --show-labels`.

## Question 6: Pod Security Policy

Pod Security Admission is switched on with labels on the namespace. From then on the API server refuses every Pod that breaks the chosen profile. The second half of the task is a Pod that satisfies `restricted` and still runs, and for nginx that takes a little extra.

### Switch on the restricted profile
The namespace is already there, so you only add the labels:
```bash
kubectl label namespace security \
  pod-security.kubernetes.io/enforce=restricted \
  pod-security.kubernetes.io/enforce-version=latest
```
`enforce` rejects Pods. The other two modes, `warn` and `audit`, only report them.

### Create the Pod
```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: secure-pod
  namespace: security
spec:
  securityContext:
    runAsNonRoot: true
    runAsUser: 1000
    seccompProfile:
      type: RuntimeDefault
  containers:
  - name: nginx
    image: nginx
    securityContext:
      allowPrivilegeEscalation: false
      runAsNonRoot: true
      runAsUser: 1000
      capabilities:
        drop: ["ALL"]
    volumeMounts:
    - name: html
      mountPath: /usr/share/nginx/html
    - name: cache
      mountPath: /var/cache/nginx
    - name: run
      mountPath: /run
  volumes:
  - name: html
    emptyDir: {}
  - name: cache
    emptyDir: {}
  - name: run
    emptyDir: {}
EOF
```
- `seccompProfile`, `runAsNonRoot`, `allowPrivilegeEscalation` and dropping all capabilities are what `restricted` demands. Miss one, and the error message names it.
- `cache` and `run` are not in the question. nginx writes to these two folders when it starts, and user 1000 isn't allowed to do that in the image. Without the two volumes the container would crash again and again.

### Check your work
```bash
kubectl wait --for=condition=Ready pod/secure-pod -n security --timeout=120s
kubectl exec secure-pod -n security -- id -u
```
```output
1000
```
Look at `kubectl get pod secure-pod -n security` too: the restarts should stay at 0.

### Good to know
- If you want to see the profile at work, try `kubectl run test --image=nginx -n security`. The API server answers with a list of everything that is missing. That list is also a good template when you have to repair a Pod.

## Question 7: Node Taints and Tolerations

A taint on a node keeps Pods away. A toleration in a Pod says that it doesn't mind that taint. `normal-deploy` therefore needs nothing special: without a toleration it can't get onto the node.

### Taint the node
```bash
kubectl taint node k3d-cluster-agent-1 special-workload=true:NoSchedule
```
The format is `key=value:effect`.

### Create the Deployment with the toleration
```bash
kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: toleration-deploy
  namespace: scheduling
spec:
  replicas: 2
  selector:
    matchLabels:
      app: toleration-deploy
  template:
    metadata:
      labels:
        app: toleration-deploy
    spec:
      tolerations:
      - key: special-workload
        operator: Equal
        value: "true"
        effect: NoSchedule
      containers:
      - name: nginx
        image: nginx
EOF
```
`tolerations` belongs to the Pod, next to `containers`. The value needs quotes, because the field only accepts text and a bare `true` is a boolean.

### Create the normal Deployment
```bash
kubectl create deployment normal-deploy --image=nginx --replicas=2 -n scheduling
```

### Check your work
```bash
kubectl rollout status deployment toleration-deploy -n scheduling --timeout=120s
kubectl rollout status deployment normal-deploy -n scheduling --timeout=120s
kubectl get pods -n scheduling -o wide
```
No Pod of `normal-deploy` runs on `k3d-cluster-agent-1`.

### Good to know
- A toleration allows, it doesn't attract. The Pods of `toleration-deploy` may well run on another node, and that is fine here. To force them onto the tainted node, you would add a node affinity.
- To remove a taint, repeat the command with a minus at the end: `kubectl taint node k3d-cluster-agent-1 special-workload=true:NoSchedule-`.

## Question 8: StatefulSet and Headless Service

A StatefulSet gives each Pod a fixed name (`web-0`, `web-1`, `web-2`) and its own claim. A headless Service, one without an IP address of its own, turns these names into DNS names. Create the Service first, then the StatefulSet that refers to it.

### Create the headless Service
```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Service
metadata:
  name: web-svc
  namespace: stateful
spec:
  clusterIP: None
  selector:
    app: web
  ports:
  - name: http
    port: 80
EOF
```
`clusterIP: None` is the one line that makes it headless.

### Create the StatefulSet
There is no `kubectl create statefulset`. Take a Deployment as the frame, change the kind, and add `serviceName` and `volumeClaimTemplates`.
```bash
kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: StatefulSet
metadata:
  name: web
  namespace: stateful
spec:
  serviceName: web-svc
  replicas: 3
  selector:
    matchLabels:
      app: web
  template:
    metadata:
      labels:
        app: web
    spec:
      containers:
      - name: nginx
        image: nginx
        ports:
        - name: http
          containerPort: 80
        volumeMounts:
        - name: www
          mountPath: /usr/share/nginx/html
  volumeClaimTemplates:
  - metadata:
      name: www
    spec:
      storageClassName: cold
      accessModes:
      - ReadWriteOnce
      resources:
        requests:
          storage: 1Gi
EOF
```
- There is no `volumes` section. The claim template takes its place, and `volumeMounts` refers to the name of the template.
- The name of the template is up to you. It becomes part of the claims: `www-web-0`, `www-web-1` and `www-web-2`.
- The Pods start one after the other by default. You don't have to set anything for "in sequence".

### Check your work
```bash
kubectl rollout status statefulset web -n stateful --timeout=300s
kubectl get pods,pvc -n stateful
kubectl exec web-0 -n stateful -- getent hosts web-1.web-svc
```
Three Pods, three `Bound` claims, and the last command prints the address of `web-1`. That is the stable network identity: `name-of-the-pod.name-of-the-service`.

### Good to know
- If you delete a StatefulSet, its claims stay. Kubernetes doesn't want to throw away your data without asking.

## Question 9: DNS Configuration and Debugging

Four objects that build on each other. The order matters, because the test Pod calls the Service as soon as it starts. Take care of its last requirement as well: an extra search domain is set with `dnsConfig`.

### Create the Deployment and the Service
```bash
kubectl create deployment web-app --image=nginx --replicas=3 -n dns-debug
kubectl expose deployment web-app --name=web-svc --port=80 -n dns-debug
kubectl rollout status deployment web-app -n dns-debug --timeout=120s
```
`kubectl create deployment` labels the Pods with `app=web-app` by itself, exactly as the question wants.

### Create the ConfigMap
```bash
kubectl create configmap dns-config -n dns-debug \
  --from-literal=SHORT_NAME=web-svc \
  --from-literal=FULL_NAME=web-svc.dns-debug.svc.cluster.local
```

### Create the test Pod
```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: dns-test
  namespace: dns-debug
spec:
  dnsConfig:
    searches:
    - kube-system.svc.cluster.local
  containers:
  - name: busybox
    image: busybox
    envFrom:
    - configMapRef:
        name: dns-config
    command: ["sh", "-c", "wget -qO- http://$SHORT_NAME && wget -qO- http://$FULL_NAME && sleep 36000"]
EOF
```
The search domains are what Linux tries to append to a short name. Those from `dnsConfig` are **added** to the ones of the cluster, as long as you leave `dnsPolicy` alone. With `dnsPolicy: None` you would have to write down all of them yourself, plus the address of the DNS server.

### Check your work
```bash
kubectl wait --for=condition=Ready pod/dns-test -n dns-debug --timeout=120s
kubectl exec dns-test -n dns-debug -- cat /etc/resolv.conf
kubectl logs dns-test -n dns-debug | grep title
```
The `search` line contains the usual domains (`dns-debug.svc.cluster.local` and so on) and your `kube-system.svc.cluster.local`. The log has the title of the nginx page twice, once for each name.

### Good to know
- If the Pod restarts all the time, one of the two `wget` calls fails. They are joined with `&&`, so the first error ends the container. `kubectl logs dns-test -n dns-debug` shows which one.

## Question 10: Basic DNS Service Discovery

The Pod should look up the Service under its short name and its full name, and write both answers into a file. The shell inside the container does that with a redirect. Then it has to stay alive, or nobody can read the file.

### Create the Deployment and the Service
```bash
kubectl create deployment dns-app --image=nginx --replicas=2 -n dns-config
kubectl expose deployment dns-app --name=dns-svc --port=80 -n dns-config
kubectl rollout status deployment dns-app -n dns-config --timeout=120s
```
Do this before you create the Pod. Otherwise the lookup runs before the name exists, and the file contains an error.

### Create the Pod that runs the lookups
```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: dns-tester
  namespace: dns-config
spec:
  containers:
  - name: dnstools
    image: infoblox/dnstools
    command:
    - sh
    - -c
    - |
      nslookup dns-svc > /tmp/dns-test.txt
      nslookup dns-svc.dns-config.svc.cluster.local >> /tmp/dns-test.txt
      sleep 36000
EOF
```
The first line writes the file with `>`, the second one appends with `>>`. With `>` twice you would lose the first result.

### Check your work
```bash
kubectl wait --for=condition=Ready pod/dns-tester -n dns-config --timeout=120s
sleep 3
kubectl exec dns-tester -n dns-config -- cat /tmp/dns-test.txt
```
Both lookups return the same address, and it is the `CLUSTER-IP` that `kubectl get service dns-svc -n dns-config` shows.

### Good to know
- The short name only works from the same namespace. From elsewhere you need at least `dns-svc.dns-config`.

## Question 11: Helm Chart Deployment

The type of the Service and the number of replicas are values of the chart. You set them when you install it, not afterwards with kubectl. Otherwise the next `helm upgrade` would undo your change.

### Add the repository
```bash
helm repo add bitnami https://charts.bitnami.com/bitnami
helm repo update
```

### Install the chart with your settings
```bash
helm install web-release bitnami/nginx -n helm-test \
  --set service.type=NodePort \
  --set replicaCount=2
kubectl rollout status deployment web-release-nginx -n helm-test --timeout=300s
```
The dot in `service.type` stands for one level in the values file. If you don't know the names, `helm show values bitnami/nginx | less` lists them all.

### Check your work
```bash
helm list -n helm-test
helm get values web-release -n helm-test
kubectl get deployment,service -n helm-test
```
The release is `deployed`, the Deployment shows `2/2`, and the Service has the type `NodePort`. `helm get values` shows only what you have set yourself, which is handy for spotting a typo.

### Good to know
- Helm also works per namespace. `helm list` without `-n helm-test` shows nothing here.

## Question 12: Kustomize Configuration

The base holds what all environments share. The overlay lists only the differences and leaves the base untouched. Kustomize is built into kubectl, you apply a directory with `-k`.

### Write the base
The setup has already created `base/kustomization.yaml`. It refers to a `deployment.yaml`, and that file is missing. Let kubectl generate it:
```bash
cd /tmp/exam/kustomize
kubectl create deployment nginx --image=nginx --replicas=2 --dry-run=client -o yaml > base/deployment.yaml
cat base/kustomization.yaml
```

### Write the overlay
```bash
cat > overlays/production/kustomization.yaml <<'EOF'
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
namespace: kustomize
resources:
- ../../base
labels:
- pairs:
    environment: production
  includeTemplates: true
configMapGenerator:
- name: nginx-config
  literals:
  - index.html=Welcome to Production
replicas:
- name: nginx
  count: 3
patches:
- patch: |-
    apiVersion: apps/v1
    kind: Deployment
    metadata:
      name: nginx
    spec:
      template:
        spec:
          containers:
          - name: nginx
            volumeMounts:
            - name: nginx-index
              mountPath: /usr/share/nginx/html
          volumes:
          - name: nginx-index
            configMap:
              name: nginx-config
EOF
```
- `includeTemplates: true` puts the label on the Pods too, not only on the Deployment.
- `replicas` has its own short form, so you don't need a patch for it.
- The patch looks like a piece of a Deployment, and Kustomize merges it into the base. The container is found by its name, `nginx`.
- In the volume you write plain `nginx-config`. The real ConfigMap gets a suffix like `nginx-config-7f8k2m`, and Kustomize replaces the reference for you.

### Apply the overlay
Look at the result before you send it. This costs two seconds and shows every indentation mistake:
```bash
kubectl kustomize overlays/production
kubectl apply -k overlays/production
```

### Check your work
```bash
kubectl rollout status deployment nginx -n kustomize --timeout=120s
kubectl get deployment nginx -n kustomize --show-labels
kubectl exec deploy/nginx -n kustomize -- curl -s localhost
```
Three replicas, the label `environment=production`, and nginx answers with `Welcome to Production`.

### Good to know
- The suffix of the ConfigMap depends on its content. A change in the content gives it a new name, and that makes the Deployment start new Pods.

## Question 13: Gateway API Configuration

The Gateway API splits what an Ingress does into two objects: the Gateway opens a port, the HTTPRoute decides which Service gets a request. The Gateway API isn't part of Kubernetes itself, but its resource types have been installed for this question.

### Create the two applications
The Services should listen on 8080, nginx listens on 80. `--target-port` connects the two:
```bash
kubectl create deployment app1 --image=nginx -n gateway
kubectl create deployment app2 --image=nginx -n gateway
kubectl expose deployment app1 --name=app1-svc --port=8080 --target-port=80 -n gateway
kubectl expose deployment app2 --name=app2-svc --port=8080 --target-port=80 -n gateway
```

### Create the Gateway
```bash
kubectl apply -f - <<'EOF'
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata:
  name: main-gateway
  namespace: gateway
spec:
  gatewayClassName: standard
  listeners:
  - name: http
    protocol: HTTP
    port: 80
EOF
```
`gatewayClassName` is a required field and says which controller handles the Gateway. In the exam, look it up with `kubectl get gatewayclass`. There is none in this cluster, so any name does.

### Create the route
```bash
kubectl apply -f - <<'EOF'
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: app-routes
  namespace: gateway
spec:
  parentRefs:
  - name: main-gateway
  rules:
  - matches:
    - path:
        type: PathPrefix
        value: /app1
    backendRefs:
    - name: app1-svc
      port: 8080
  - matches:
    - path:
        type: PathPrefix
        value: /app2
    backendRefs:
    - name: app2-svc
      port: 8080
EOF
```
`parentRefs` connects the route to the Gateway. Without it the route exists but belongs to nobody. The port in `backendRefs` is the port of the Service, not the one of the container.

### Check your work
```bash
kubectl rollout status deployment app1 -n gateway --timeout=120s
kubectl rollout status deployment app2 -n gateway --timeout=120s
kubectl get gateway,httproute -n gateway
kubectl get endpoints app1-svc app2-svc -n gateway
```
Both Services have an endpoint that ends in `:80`.

### Good to know
- You can't send a request through this Gateway. No controller for it runs in the cluster, so it never gets an address. The question is about the objects.
- Put both rules into one HTTPRoute. The check only looks at the first route in the namespace.

## Question 14: Resource Limits and Quotas

The two objects are easy to confuse. A LimitRange looks at one container at a time and fills in values that are missing. A ResourceQuota counts everything in the namespace together.

### Create the LimitRange
```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: LimitRange
metadata:
  name: container-limits
  namespace: limits
spec:
  limits:
  - type: Container
    defaultRequest:
      cpu: 100m
      memory: 128Mi
    default:
      cpu: 200m
      memory: 256Mi
    max:
      cpu: 500m
      memory: 512Mi
EOF
```
The naming is a trap: `default` is the default **limit**, and only `defaultRequest` is the request.

### Create the quota
```bash
kubectl create quota namespace-quota --hard=cpu=2,memory=2Gi,pods=5 -n limits
```

### Create the Deployment
```bash
kubectl create deployment test-limits --image=nginx --replicas=2 -n limits
```
Leave out the resources on purpose. The Pods should get them from the LimitRange, that is what this Deployment proves. The order counts as well: the LimitRange only changes Pods that are created after it.

### Check your work
```bash
kubectl rollout status deployment test-limits -n limits --timeout=120s
kubectl get pods -n limits -l app=test-limits -o jsonpath='{range .items[*]}{.spec.containers[0].resources}{"\n"}{end}'
kubectl describe quota namespace-quota -n limits
```
Each Pod has requests and limits, although you never wrote any. The quota counts them:
```output
Resource  Used   Hard
--------  ----   ----
cpu       200m   2
memory    256Mi  2Gi
pods      2      5
```

### Good to know
- With this quota but without the LimitRange, no Pod would start. If a quota covers CPU and memory, every container has to state its requests. You would see the error in the events of the ReplicaSet, not at the Deployment.

## Question 15: Horizontal Pod Autoscaling

A Deployment with resources and an autoscaler on top. The percentage refers to the CPU request, so 50% means an average of 50m per Pod here.

### Create the Deployment
```bash
kubectl create deployment resource-consumer -n monitoring --replicas=3 \
  --image=gcr.io/kubernetes-e2e-test-images/resource-consumer:1.5
kubectl set resources deployment resource-consumer -n monitoring \
  --requests=cpu=100m,memory=128Mi --limits=cpu=200m,memory=256Mi
kubectl rollout status deployment resource-consumer -n monitoring --timeout=180s
```

### Create the autoscaler
```bash
kubectl apply -f - <<'EOF'
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata:
  name: resource-consumer
  namespace: monitoring
spec:
  scaleTargetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: resource-consumer
  minReplicas: 3
  maxReplicas: 6
  metrics:
  - type: Resource
    resource:
      name: cpu
      target:
        type: Utilization
        averageUtilization: 50
EOF
```
`autoscaling/v2` can do more than `v1`, for example scale by memory. For a plain CPU target both are fine. `kubectl autoscale` with `--min=3 --max=6` and the CPU target is the quick way in the exam.

### Check your work
The numbers of a new Pod take up to a minute. This waits until all three have some:
```bash
timeout 180 bash -c 'until [ "$(kubectl top pods -n monitoring -l app=resource-consumer --no-headers 2>/dev/null | wc -l)" -ge 3 ]; do sleep 5; done'
kubectl top pods -n monitoring -l app=resource-consumer
kubectl get hpa resource-consumer -n monitoring
```
You see three Pods with a very low usage. The autoscaler shows a real percentage in front of `/50%` and keeps 3 replicas, because there is no load.

### Good to know
- One of the checks reads the usage of each Pod. If you start the check right after creating the Deployment, it can fail only because the numbers aren't there yet.

## Question 16: RBAC Configuration

Three groups of permissions, three rules in one Role. The part that costs points is the API group: Pods and ConfigMaps are in the core group, Deployments are in `apps`.

### Create the ServiceAccount
```bash
kubectl create serviceaccount app-admin -n cluster-admin
```

### Create the Role
`kubectl create role` gives every resource the same verbs, so it can't express this. Write the rules yourself:
```bash
kubectl apply -f - <<'EOF'
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: app-admin
  namespace: cluster-admin
rules:
- apiGroups: [""]
  resources: ["pods"]
  verbs: ["get", "list", "watch"]
- apiGroups: ["apps"]
  resources: ["deployments"]
  verbs: ["get", "list", "watch", "update"]
- apiGroups: [""]
  resources: ["configmaps"]
  verbs: ["create", "delete"]
EOF
```
The empty text `""` is the core group. If you put Deployments there, the Role is created without an error and has no effect. When you don't know a group, `kubectl api-resources` lists them.

### Bind the Role
```bash
kubectl create rolebinding app-admin --role=app-admin --serviceaccount=cluster-admin:app-admin -n cluster-admin
```
The question leaves the names of the Role and the binding open. One name for everything that belongs together is easy to find again.

### Create the Pod
```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: admin-pod
  namespace: cluster-admin
spec:
  serviceAccountName: app-admin
  containers:
  - name: kubectl
    image: bitnami/kubectl:latest
    command: ["sleep", "3600"]
    volumeMounts:
    - name: token
      mountPath: /var/run/secrets/tokens
      readOnly: true
  volumes:
  - name: token
    projected:
      sources:
      - serviceAccountToken:
          path: token
          expirationSeconds: 3600
EOF
```
Kubernetes mounts a token into every Pod anyway, below `/var/run/secrets/kubernetes.io/serviceaccount`. The `projected` volume is how you ask for one explicitly, with your own path and lifetime.

### Check your work
```bash
kubectl wait --for=condition=Ready pod/admin-pod -n cluster-admin --timeout=180s
kubectl auth can-i update deployments --as=system:serviceaccount:cluster-admin:app-admin -n cluster-admin
kubectl auth can-i create configmaps --as=system:serviceaccount:cluster-admin:app-admin -n cluster-admin
kubectl auth can-i create pods --as=system:serviceaccount:cluster-admin:app-admin -n cluster-admin
```
```output
yes
yes
no
```

### Good to know
- Always add `-n` to `kubectl auth can-i`. A Role is valid in its own namespace only, and without `-n` you ask about `default` and get a misleading `no`.

## Question 17: Network Policies

The traffic should flow in one direction: web to api, api to db, and nothing else. Start with a policy that blocks everything, then open the two connections. Each connection needs a permission on both ends: one for leaving the first Pod and one for entering the second.

### Create the three Deployments
```bash
kubectl create deployment web --image=nginx -n network
kubectl create deployment api --image=nginx -n network
kubectl create deployment db --image=postgres -n network
kubectl set env deployment/db POSTGRES_HOST_AUTH_METHOD=trust -n network
```
`kubectl create deployment` sets the label `app=<name>` for you. PostgreSQL doesn't start without a password or this variable, so don't skip the last line.

### Block everything
```bash
kubectl apply -f - <<'EOF'
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: default-deny
  namespace: network
spec:
  podSelector: {}
  policyTypes:
  - Ingress
  - Egress
EOF
```
The empty `podSelector` selects every Pod of the namespace. Both directions are listed, but there is no rule that allows anything.

### Allow web to api and api to db
```bash
kubectl apply -f - <<'EOF'
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: web-policy
  namespace: network
spec:
  podSelector:
    matchLabels:
      app: web
  policyTypes:
  - Egress
  egress:
  - to:
    - podSelector:
        matchLabels:
          app: api
---
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: api-policy
  namespace: network
spec:
  podSelector:
    matchLabels:
      app: api
  policyTypes:
  - Ingress
  - Egress
  ingress:
  - from:
    - podSelector:
        matchLabels:
          app: web
  egress:
  - to:
    - podSelector:
        matchLabels:
          app: db
---
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: db-policy
  namespace: network
spec:
  podSelector:
    matchLabels:
      app: db
  policyTypes:
  - Ingress
  ingress:
  - from:
    - podSelector:
        matchLabels:
          app: api
EOF
```
Policies add up. Whatever one of them allows is allowed, no matter what `default-deny` says.

### Check your work
```bash
kubectl rollout status deployment web -n network --timeout=180s
kubectl rollout status deployment api -n network --timeout=180s
kubectl rollout status deployment db -n network --timeout=180s
API_IP=$(kubectl get pods -n network -l app=api -o jsonpath='{.items[0].status.podIP}')
WEB_IP=$(kubectl get pods -n network -l app=web -o jsonpath='{.items[0].status.podIP}')
kubectl exec deploy/web -n network -- curl -s -m 5 -o /dev/null -w 'web to api: %{http_code}\n' "http://$API_IP"
kubectl exec deploy/api -n network -- curl -s -m 5 -o /dev/null -w 'api to web: %{http_code}\n' "http://$WEB_IP"
```
```output
web to api: 200
api to web: 000
command terminated with exit code ...
```
The way back is closed, and `000` means that no answer came. That's the result you want.

### Good to know
- The test uses IP addresses for a reason. Blocking outgoing traffic also blocks DNS, so names of Services can't be resolved any more. In a real cluster you would add an egress rule for port 53 to `kube-system`.
- The answer to an allowed request is always let through. You don't need a rule for it.

## Question 18: Rolling Updates

The order of the steps is the whole task: create, update, save the history, roll back. Wait for each rollout before you start the next one.

### Create the first version with the update strategy
```bash
kubectl create deployment app-v1 --image=nginx:1.19 --replicas=4 -n upgrade
kubectl patch deployment app-v1 -n upgrade -p '{"spec":{"strategy":{"rollingUpdate":{"maxUnavailable":1,"maxSurge":1}}}}'
kubectl rollout status deployment app-v1 -n upgrade --timeout=180s
```
`maxUnavailable: 1` allows one Pod fewer than the four during the update, `maxSurge: 1` one more. If you don't set them, both default to 25%. For four Pods that also makes one, but the check wants to see the number.

### Update the image and record why
```bash
kubectl set image deployment/app-v1 nginx=nginx:1.20 -n upgrade
kubectl annotate deployment/app-v1 kubernetes.io/change-cause="update to nginx:1.20" -n upgrade
kubectl rollout status deployment app-v1 -n upgrade --timeout=180s
```
The annotation is what fills the column `CHANGE-CAUSE`. The old flag `--record` did the same, but it is deprecated.

### Save the history
```bash
kubectl rollout history deployment app-v1 -n upgrade > /tmp/exam/rollout-history.txt
cat /tmp/exam/rollout-history.txt
```
```output
deployment.apps/app-v1
REVISION  CHANGE-CAUSE
1         <none>
2         update to nginx:1.20
```
Do this before the rollback. Afterwards revision 1 is gone from the list, because it comes back as revision 3.

### Roll back
```bash
kubectl rollout undo deployment/app-v1 -n upgrade
kubectl rollout status deployment app-v1 -n upgrade --timeout=180s
```
`undo` goes back to the previous revision. For an older one you would add `--to-revision=<number>`.

### Check your work
```bash
sleep 30
kubectl get replicasets,pods -n upgrade -o wide
```
Two ReplicaSets: the one with `nginx:1.19` has 4 Pods, the one with `nginx:1.20` has 0. The empty one stays, and that is what makes a rollback possible. The wait at the beginning gives the last old Pods time to finish.

## Question 19: Pod Priority and Anti-affinity

A PriorityClass gives a number a name, and the Pod refers to the name. When there is no room for an important Pod, the scheduler can remove less important ones for it. The anti-affinity needs a label, because it can only avoid Pods by their labels.

### Create the two classes
```bash
kubectl create priorityclass high-priority --value=1000
kubectl create priorityclass low-priority --value=100
```
A PriorityClass is valid in the whole cluster, so there is no `-n`.

### Create the two Pods
Both get the label `group=priority-test`, and both refuse a node on which a Pod with this label already runs.
```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: high-priority
  namespace: scheduling
  labels:
    group: priority-test
spec:
  priorityClassName: high-priority
  affinity:
    podAntiAffinity:
      requiredDuringSchedulingIgnoredDuringExecution:
      - labelSelector:
          matchLabels:
            group: priority-test
        topologyKey: kubernetes.io/hostname
  containers:
  - name: nginx
    image: nginx
---
apiVersion: v1
kind: Pod
metadata:
  name: low-priority
  namespace: scheduling
  labels:
    group: priority-test
spec:
  priorityClassName: low-priority
  affinity:
    podAntiAffinity:
      requiredDuringSchedulingIgnoredDuringExecution:
      - labelSelector:
          matchLabels:
            group: priority-test
        topologyKey: kubernetes.io/hostname
  containers:
  - name: nginx
    image: nginx
EOF
```
You write the name of the class, not the number. Kubernetes fills in `priority: 1000` itself.

### Check your work
```bash
kubectl wait --for=condition=Ready pod/high-priority pod/low-priority -n scheduling --timeout=120s
kubectl get pods high-priority low-priority -n scheduling -o custom-columns=NAME:.metadata.name,PRIORITY:.spec.priority,NODE:.spec.nodeName
```
The priorities are 1000 and 100, and the two nodes are different.

### Good to know
- Keep the experiment for the end, after you have your points. It can remove the Pod `low-priority`, and a Pod without a Deployment doesn't come back.
- If you try it later, watch `kubectl get events -n scheduling`. A Pod that had to make room for a more important one has an event with the reason `Preempted`.

## Question 20: Troubleshooting Application

The question already lists the three mistakes. It still pays to look at the symptom first, so that you recognise it next time. Then change all three values in one go, which means only one rollout.

### See what goes wrong
```bash
kubectl get pods -n troubleshoot
kubectl describe pods -n troubleshoot -l app=failing-app | grep -A 8 Events
```
The restarts go up, and the events say `Liveness probe failed` with `connection refused` on port 8080. nginx is running fine on port 80. Kubernetes asks at the wrong door, gets no answer and restarts a healthy container.

### Correct the three values
```bash
kubectl patch deployment failing-app -n troubleshoot --type=json -p '[
  {"op": "replace", "path": "/spec/template/spec/containers/0/ports/0/containerPort", "value": 80},
  {"op": "replace", "path": "/spec/template/spec/containers/0/resources/limits/memory", "value": "256Mi"},
  {"op": "replace", "path": "/spec/template/spec/containers/0/livenessProbe/httpGet/port", "value": 80}
]'
```
In the exam, `kubectl edit deployment failing-app -n troubleshoot` is quicker. Change the same three lines and save.

### Check your work
```bash
kubectl rollout status deployment failing-app -n troubleshoot --timeout=180s
sleep 15
kubectl get pods -n troubleshoot
```
Three Pods, `1/1`, no restarts. The wait is there because a Pod with a wrong probe also looks healthy for the first few seconds. An old Pod can still be in the list as `Terminating`, it's gone soon.

### Good to know
- `containerPort` is only a piece of information, it doesn't open or close anything. The port in the probe was the one that broke the application.
