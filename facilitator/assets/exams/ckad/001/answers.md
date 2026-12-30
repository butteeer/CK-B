# CKAD Practice Exam - Answers

## Question 1: Create a deployment called nginx-deployment in the namespace dev with 3 replicas and image nginx:latest

The namespace `dev` doesn't exist yet. Create it, then the Deployment takes one command. Three Pods "at all times" is what a Deployment does anyway: it replaces every Pod that disappears.

### Create the namespace and the Deployment
```bash
kubectl create namespace dev
kubectl create deployment nginx-deployment --image=nginx:latest --replicas=3 -n dev
```
Don't forget `-n dev` on the second line. Without it, the Deployment ends up in `default` and none of the checks will find it.

### Check your work
```bash
kubectl rollout status deployment nginx-deployment -n dev --timeout=120s
kubectl get deployment nginx-deployment -n dev
```
```output
NAME               READY   UP-TO-DATE   AVAILABLE   AGE
nginx-deployment   3/3     3            3           20s
```

### Good to know
- If a question makes you work in one namespace for a while, set it once: `kubectl config set-context --current --namespace=dev`. Switch back afterwards.

## Question 2: Create a PersistentVolume named 'pv-storage' with 1Gi capacity, access mode ReadWriteOnce, hostPath type at /mnt/data, and reclaim policy Retain

There is no `kubectl create` command for a PersistentVolume, so this is about writing the manifest quickly. Take the hostPath example from the documentation page [Configure a Pod to Use a PersistentVolume](https://kubernetes.io/docs/tasks/configure-pod-container/configure-persistent-volume-storage/) and change it.

### Create the PersistentVolume
```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: PersistentVolume
metadata:
  name: pv-storage
spec:
  capacity:
    storage: 1Gi
  accessModes:
  - ReadWriteOnce
  persistentVolumeReclaimPolicy: Retain
  hostPath:
    path: /mnt/data
EOF
```
The size sits under `capacity` here. In a claim it would be `resources.requests`, and the two are often confused. A PersistentVolume belongs to the whole cluster, so it needs no namespace.

### Check your work
```bash
kubectl get pv pv-storage
```
```output
NAME         CAPACITY   ACCESS MODES   RECLAIM POLICY   STATUS      ...
pv-storage   1Gi        RWO            Retain           Available   ...
```
`Available` means that no claim uses it yet.

### Good to know
- `Retain` keeps the volume and its data after the claim is deleted. It is also the default for a volume that you create by hand, but when a question names the policy, write it down.

## Question 3: Create a StorageClass named 'fast-storage' with provisioner 'kubernetes.io/no-provisioner' and volumeBindingMode 'WaitForFirstConsumer'

A StorageClass is a very short manifest. The provisioner and the binding mode are the only two settings you need.

### Create the StorageClass
```bash
kubectl apply -f - <<'EOF'
apiVersion: storage.k8s.io/v1
kind: StorageClass
metadata:
  name: fast-storage
provisioner: kubernetes.io/no-provisioner
volumeBindingMode: WaitForFirstConsumer
EOF
```
Both settings are at the top level, a StorageClass has no `spec`.

With `WaitForFirstConsumer`, a claim isn't connected to a volume until a Pod uses it. That matters for local disks: the scheduler first picks a node, and only then is a volume chosen that this node can reach.

### Check your work
```bash
kubectl get storageclass fast-storage
```
You should see `WaitForFirstConsumer` in the column `VOLUMEBINDINGMODE`. If it says `Immediate`, the field was missing. Delete the class and create it again, because the binding mode can't be changed later.

### Good to know
- Despite what the question says about "dynamically provision", `kubernetes.io/no-provisioner` creates no volumes by itself. Somebody has to add the PersistentVolumes by hand.

## Question 4: Create a PersistentVolumeClaim named 'pvc-app' that requests 500Mi of storage with ReadWriteOnce access mode and uses the 'fast-storage' StorageClass

The claim says how much storage the application wants and from which class. It has to name the class `fast-storage` from question 3.

### Create the claim
```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: pvc-app
  namespace: storage-test
spec:
  storageClassName: fast-storage
  accessModes:
  - ReadWriteOnce
  resources:
    requests:
      storage: 500Mi
EOF
```
If you leave out `storageClassName`, the claim gets the default class of the cluster instead.

### Check your work
```bash
kubectl get pvc pvc-app -n storage-test
```
Expect `Pending`, and don't try to repair it. The class waits for a Pod that uses the claim, and no Pod does so yet. `kubectl describe pvc pvc-app -n storage-test` tells you the reason at the bottom, under `Events`.

### Good to know
- Most fields of a claim can't be changed after you create it. If you made a mistake, delete the claim and apply the corrected manifest.

## Question 5: The deployment 'broken-app' in namespace 'troubleshooting' is failing to start. Identify and fix the issue

When Pods don't start, go from the outside to the inside: first the status of the Pods, then the events of one of them. The events nearly always name the cause.

### Find out why the Pods don't start
```bash
kubectl get pods -n troubleshooting -l app=broken-app
kubectl describe pods -n troubleshooting -l app=broken-app
```
The status is `ErrImagePull` or `ImagePullBackOff`. So the container never ran, and `kubectl logs` can't help. The events at the end of `describe` say that the image `nginx:nonexistentversion` was not found. `nginx` is right, only the tag doesn't exist.

### Set an image that exists
```bash
kubectl set image deployment/broken-app app=nginx:latest -n troubleshooting
```
`app` is the name of the container, not of the Deployment. You find it in the output of `describe` or with `kubectl get deployment broken-app -n troubleshooting -o wide`.

### Check your work
```bash
kubectl rollout status deployment broken-app -n troubleshooting --timeout=120s
kubectl get pods -n troubleshooting -l app=broken-app
```
Both Pods are `Running` and `1/1`. The Pods with the wrong image disappear by themselves.

### Good to know
- Fix the Deployment, not the Pods. If you delete or change a Pod, the Deployment creates the next one from its template, with the same mistake.
- Any existing tag of `nginx` is accepted here.

## Question 6: Create a multi-container pod with sidecar logging pattern

One Pod, two containers, one shared folder. The sidecar writes a date into the folder every ten seconds, and the main container can read it because both mount the same volume.

### Create the Pod
`kubectl run sidecar-pod --image=nginx -n troubleshooting --dry-run=client -o yaml` gives you the frame. Add the second container and the volume.
```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: sidecar-pod
  namespace: troubleshooting
spec:
  containers:
  - name: nginx
    image: nginx
    volumeMounts:
    - name: log-volume
      mountPath: /var/my-log
  - name: sidecar
    image: busybox
    command: ["sh", "-c", "while true; do date >> /var/my-log/date.log; sleep 10; done"]
    volumeMounts:
    - name: log-volume
      mountPath: /var/my-log
  volumes:
  - name: log-volume
    emptyDir: {}
EOF
```
The question gives the volume a name but no type. `emptyDir` is the usual choice for sharing files inside a Pod: it starts empty and is deleted together with the Pod.

### Check your work
Look at the file through the nginx container, not through the one that writes it:
```bash
kubectl wait --for=condition=Ready pod/sidecar-pod -n troubleshooting --timeout=120s
kubectl exec sidecar-pod -n troubleshooting -c nginx -- cat /var/my-log/date.log
```
If you see a date, the volume is shared.

### Good to know
- Kubernetes also has "native" sidecars: init containers with `restartPolicy: Always`. Don't use one here. The check for the shared volume only looks at the two normal containers.

## Question 7: Service 'web-service' in namespace 'troubleshooting' is not routing traffic to pods properly. Identify and fix the issue

A Service finds its Pods by their labels and sends the traffic to one port. Those are the two things to compare, and here both are wrong.

### Look for the Pods behind the Service
```bash
kubectl get endpoints web-service -n troubleshooting
kubectl get service web-service -n troubleshooting -o wide
kubectl get pods -n troubleshooting --show-labels
```
The endpoints are the addresses of the Pods that the Service has found. They show `<none>`, so the selector matches nothing. The other two outputs tell you why: the Service looks for `app=web`, the Pods are labelled `app=web-app`.

### Compare the ports
```bash
kubectl get service web-service -n troubleshooting -o jsonpath='{.spec.ports[0].targetPort}{"\n"}'
kubectl get deployment web-app -n troubleshooting -o jsonpath='{.spec.template.spec.containers[0].ports[0].containerPort}{"\n"}'
```
```output
3030
80
```
This is the second mistake. If you had only fixed the selector, there would be endpoints, but every request would be refused.

### Fix the selector and the port
```bash
kubectl patch service web-service -n troubleshooting -p '{"spec":{"selector":{"app":"web-app"},"ports":[{"port":80,"targetPort":80}]}}'
```
`kubectl edit service web-service -n troubleshooting` does the same in an editor, and is probably faster for you in the exam. Change the Service, not the labels of the Pods: the Deployment owns those.

### Check your work
Only Pods that are ready appear in the endpoints, so wait for them first:
```bash
kubectl rollout status deployment web-app -n troubleshooting --timeout=120s
kubectl get endpoints web-service -n troubleshooting
```
```output
NAME          ENDPOINTS                     AGE
web-service   10.42.0.12:80,10.42.1.9:80    5m
```
Two addresses for two Pods, and both end in `:80`. Your addresses will be different.

### Good to know
- Newer versions of kubectl print a warning that `Endpoints` is deprecated in favour of EndpointSlices. The output is still correct.

## Question 8: Pod 'logging-pod' in namespace 'troubleshooting' is consuming excessive CPU resources. Set appropriate CPU and memory limits

Find the container that burns the CPU, then give it limits. The catch: the resources of a running Pod can't be changed with a normal edit here, so you have to replace the Pod.

### Find the greedy container
```bash
kubectl top pod logging-pod -n troubleshooting --containers
kubectl get pod logging-pod -n troubleshooting -o jsonpath='{range .spec.containers[*]}{.name}{": "}{.args}{"\n"}{end}'
```
`cpu-consumer` is far ahead. The second command shows why: it prints text in an endless loop without a pause. If `top` says that metrics are not available yet, wait a minute and try again.

### Replace the Pod with a limited one
This takes the Pod as it is, adds the limits to the one container and creates it again:
```bash
kubectl get pod logging-pod -n troubleshooting -o json \
  | jq '(.spec.containers[] | select(.name == "cpu-consumer") | .resources) = {limits: {cpu: "100m", memory: "50Mi"}}' \
  | kubectl replace --force --grace-period=0 -f -
```
`replace --force` deletes the old Pod and creates the new one. By hand you would do it like this: `kubectl get pod logging-pod -n troubleshooting -o yaml > pod.yaml`, add the limits in an editor, then `kubectl replace --force -f pod.yaml`.

### Check your work
```bash
kubectl wait --for=condition=Ready pod/logging-pod -n troubleshooting --timeout=120s
kubectl get pod logging-pod -n troubleshooting -o jsonpath='{range .spec.containers[*]}{.name}{": "}{.resources.limits}{"\n"}{end}'
```
```output
cpu-consumer: {"cpu":"100m","memory":"50Mi"}
normal-container: 
```
Only `cpu-consumer` is limited, and the Pod is `Running`. After a minute, `kubectl top` shows about `100m` for it.

### Good to know
- The loop still runs. A CPU limit doesn't stop a container, it only slows it down.
- When you try `kubectl edit pod` and it refuses the change, it saves your version in a file below `/tmp`. You can use exactly that file with `kubectl replace --force -f`.

## Question 9: Create a ConfigMap named 'app-config' in namespace 'workloads' containing the following key-value pairs: APP_ENV=production, LOG_LEVEL=info. Then create a Pod named 'config-pod' using 'nginx' image that mounts these configurations as environment variables

The keys of the ConfigMap are already the names of the variables you want. So you can load the whole ConfigMap with `envFrom`, and don't have to list each key.

### Create the ConfigMap
```bash
kubectl create configmap app-config -n workloads --from-literal=APP_ENV=production --from-literal=LOG_LEVEL=info
```

### Create the Pod
```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: config-pod
  namespace: workloads
spec:
  containers:
  - name: nginx
    image: nginx
    envFrom:
    - configMapRef:
        name: app-config
    resources:
      requests:
        cpu: 100m
        memory: 128Mi
      limits:
        cpu: 200m
        memory: 256Mi
EOF
```

### Check your work
Look at the variables inside the container:
```bash
kubectl wait --for=condition=Ready pod/config-pod -n workloads --timeout=120s
kubectl exec config-pod -n workloads -- env | grep -E 'APP_ENV|LOG_LEVEL'
```
```output
APP_ENV=production
LOG_LEVEL=info
```

### Good to know
- Naming each key with `env` and `configMapKeyRef` gives the same result and is accepted too. You need that form when the variable should have a different name than the key.
- A container reads its environment only when it starts. If you change the ConfigMap later, you have to recreate the Pod.

## Question 10: Create a Secret named 'db-credentials' in namespace 'workloads' containing username=admin, random=true and password=securepass. Then create a Pod named 'secure-pod' using 'mysql:9.5.0' image with these credentials set as environment variables DB_USER, MYSQL_RANDOM_ROOT_PASSWORD and DB_PASSWORD

The variables have different names than the keys in the Secret (`DB_USER` comes from `username`). That rules out `envFrom`, so each variable gets its own reference to one key.

### Create the Secret
```bash
kubectl create secret generic db-credentials -n workloads \
  --from-literal=username=admin \
  --from-literal=random=true \
  --from-literal=password=securepass
```
kubectl does the base64 encoding for you. If you write a Secret as YAML instead, use `stringData` for plain text. Plain text under `data` doesn't work.

### Create the Pod
```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: secure-pod
  namespace: workloads
spec:
  containers:
  - name: mysql
    image: mysql:9.5.0
    env:
    - name: DB_USER
      valueFrom:
        secretKeyRef:
          name: db-credentials
          key: username
    - name: MYSQL_RANDOM_ROOT_PASSWORD
      valueFrom:
        secretKeyRef:
          name: db-credentials
          key: random
    - name: DB_PASSWORD
      valueFrom:
        secretKeyRef:
          name: db-credentials
          key: password
EOF
```
`MYSQL_RANDOM_ROOT_PASSWORD` is not decoration. The MySQL image refuses to start unless you tell it what to do about the root password, and the container would crash over and over.

### Check your work
The image is large, so the first start takes a while.
```bash
kubectl wait --for=condition=Ready pod/secure-pod -n workloads --timeout=300s
kubectl exec secure-pod -n workloads -- env | grep -E 'DB_USER|DB_PASSWORD|MYSQL_RANDOM'
```
All three variables are there, with the values in plain text.

### Good to know
- Status `CreateContainerConfigError` means that the Secret or one of its keys has a different name than the one in your manifest.
- MySQL itself doesn't know `DB_USER` and `DB_PASSWORD`, they are only there for an application to read. That's how the question wants it.

## Question 11: Create a CronJob named 'log-cleaner' in namespace 'workloads' that runs hourly to clean up log files

A CronJob is a schedule with a Job inside. Most of the points here depend on knowing which setting belongs on which level.

### Create the CronJob
You can get the frame from `kubectl create cronjob log-cleaner --image=busybox --schedule="0 * * * *" -n workloads --dry-run=client -o yaml`. The policy and the history limits have no flags, you add them by hand.
```bash
kubectl apply -f - <<'EOF'
apiVersion: batch/v1
kind: CronJob
metadata:
  name: log-cleaner
  namespace: workloads
spec:
  schedule: "0 * * * *"
  concurrencyPolicy: Forbid
  successfulJobsHistoryLimit: 3
  failedJobsHistoryLimit: 1
  jobTemplate:
    spec:
      template:
        spec:
          restartPolicy: OnFailure
          containers:
          - name: log-cleaner
            image: busybox
            command: ["/bin/sh", "-c"]
            args:
            - find /var/log -type f -name "*.log" -mtime +7 -delete
EOF
```
- `0 * * * *` means minute 0 of every hour. `* * * * *` would run every minute.
- The three settings below `schedule` belong to the CronJob, not to the Job below `jobTemplate`.
- `restartPolicy` has to be `OnFailure` or `Never`. The default of a Pod, `Always`, isn't allowed in a Job.

### Check your work
Don't wait for the next full hour. Start one run now:
```bash
kubectl get cronjob log-cleaner -n workloads
kubectl create job log-cleaner-test --from=cronjob/log-cleaner -n workloads
kubectl wait --for=condition=complete job/log-cleaner-test -n workloads --timeout=90s
kubectl delete job log-cleaner-test -n workloads
```
When the test Job completes, the command works. It prints nothing, because there are no old log files in a fresh container.

### Good to know
- You can also call `find` without a shell: `command: ["find", "/var/log", "-type", "f", "-name", "*.log", "-mtime", "+7", "-delete"]`. Then every word is its own entry.
- The schedule `@hourly` is accepted as well.

## Question 12: Create a Pod named 'health-pod' in namespace 'workloads' using 'nginx' image with a liveness probe that checks the path /healthz on port 80 every 15 seconds, and a readiness probe that checks port 80 every 10 seconds

Read closely which kind of probe is wanted: the liveness probe makes an HTTP request (`httpGet`), the readiness probe only tests whether the port is open (`tcpSocket`). The image to use is `emilevauge/whoami`, as the question says.

### Create the Pod with both probes
```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: health-pod
  namespace: workloads
spec:
  containers:
  - name: whoami
    image: emilevauge/whoami
    ports:
    - containerPort: 80
    livenessProbe:
      httpGet:
        path: /healthz
        port: 80
      initialDelaySeconds: 10
      periodSeconds: 15
      timeoutSeconds: 2
      failureThreshold: 3
    readinessProbe:
      tcpSocket:
        port: 80
      initialDelaySeconds: 5
      periodSeconds: 10
      timeoutSeconds: 2
      failureThreshold: 3
EOF
```
The delay, the timeout and the threshold are up to you. These values give the application a moment to start and tolerate two failures in a row before anything happens.

### Check your work
```bash
kubectl wait --for=condition=Ready pod/health-pod -n workloads --timeout=120s
kubectl describe pod health-pod -n workloads | grep -E 'Liveness|Readiness|Restart Count'
```
You should see one line for each probe, with `period=15s` and `period=10s`, and a restart count of 0.

### Good to know
- With the plain `nginx` image this Pod would restart again and again: nginx has no page `/healthz` and answers with 404, and an HTTP probe only accepts codes from 200 to 399. `whoami` answers on every path.

## Question 13: Create a ClusterRole named 'pod-reader' that allows getting, watching, and listing pods. Then create a ClusterRoleBinding named 'read-pods' that grants this role to the user 'jane' in the namespace 'cluster-admin'

Jane should read Pods in **all** namespaces. That is why you need the cluster-wide versions of both objects, a ClusterRole and a ClusterRoleBinding. Neither belongs to a namespace, so you can ignore the namespace in the question.

### Create the role and the binding
```bash
kubectl create clusterrole pod-reader --verb=get,list,watch --resource=pods
kubectl create clusterrolebinding read-pods --clusterrole=pod-reader --user=jane
```
A RoleBinding would be the wrong tool. It can point to a ClusterRole too, but then the permission is valid in one namespace only.

### Check your work
```bash
kubectl auth can-i list pods --all-namespaces --as=jane
kubectl auth can-i delete pods --all-namespaces --as=jane
```
```output
yes
no
```

### Good to know
- User names are case-sensitive. The question writes both "jane" and "Jane", the name in backticks is the one that counts.
- You never create the user. Kubernetes has no object for users and takes the name from the certificate or token that somebody logs in with.

## Question 14: Deploy the Bitnami Nginx chart in the 'web' namespace using Helm

Three steps with Helm: add the repository, find out what the setting for the replicas is called, install. The setting is called differently in every chart, so look it up instead of guessing.

### Add the repository
```bash
helm repo add bitnami https://charts.bitnami.com/bitnami
helm repo update
```

### Find the setting for the replicas
```bash
helm show values bitnami/nginx | grep -n -i replicacount
```
It is `replicaCount`. Helm doesn't complain about a setting it doesn't know, so with a typo you would get one replica and no error.

### Install the chart
```bash
helm install nginx bitnami/nginx -n web --set replicaCount=2
kubectl rollout status deployment nginx -n web --timeout=300s
```
The first `nginx` is the name you give to this installation (Helm calls it a release), `bitnami/nginx` is the chart.

### Check your work
```bash
helm list -n web
kubectl get deployment,service -n web
```
The release is `deployed`, the Deployment shows `2/2`, and there is a Service of the type `LoadBalancer`.

### Good to know
- The external address of the Service may stay `<pending>` in this cluster. That's fine. It is also the reason not to use `helm install --wait` here, which would keep waiting for this address.
- Forgot the replicas? `helm upgrade nginx bitnami/nginx -n web --set replicaCount=2` corrects it without a new installation.

## Question 15: Create a CRD (CustomResourceDefinition) for a new resource type 'Backup' in API group 'data.example.com' with version 'v1alpha1' that includes fields 'spec.source' and 'spec.destination'

A CustomResourceDefinition teaches the API server a new type. Nobody writes one from memory: open the example under [Extend the Kubernetes API with CustomResourceDefinitions](https://kubernetes.io/docs/tasks/extend-kubernetes/custom-resources/custom-resource-definitions/), then change the names and the schema.

### Create the definition
```bash
kubectl apply -f - <<'EOF'
apiVersion: apiextensions.k8s.io/v1
kind: CustomResourceDefinition
metadata:
  name: backups.data.example.com
spec:
  group: data.example.com
  scope: Namespaced
  names:
    plural: backups
    singular: backup
    kind: Backup
    shortNames:
    - bkp
  versions:
  - name: v1alpha1
    served: true
    storage: true
    schema:
      openAPIV3Schema:
        type: object
        properties:
          spec:
            type: object
            required: ["source", "destination"]
            properties:
              source:
                type: string
                description: Location of the data to back up
              destination:
                type: string
                description: Where the backup is stored
EOF
```
- The name isn't free to choose. It must be `<plural>.<group>`, otherwise the API server rejects the object.
- `served: true` makes the version available, `storage: true` marks the one in which objects are saved. Exactly one version has to be the storage version.
- `required` stands next to `properties`, on the level of `spec`. It lists the names of the fields that must be there.

### Check your work
```bash
kubectl wait --for=condition=Established crd/backups.data.example.com --timeout=60s
kubectl get backups
kubectl explain backup.spec
```
`No resources found` is the right answer to the second command: the type exists, there are just no objects yet. `explain` lists your two fields with their descriptions and marks them as required.

### Good to know
- Short names, the scope and the descriptions are your choice. Only `source` and `destination` as strings are checked.

## Question 16: Create a NetworkPolicy named 'allow-traffic' in namespace 'networking' that allows traffic to pods with label 'app=web' only from pods with label 'tier=frontend' on port 80

Once a NetworkPolicy selects a Pod for incoming traffic, everything it doesn't allow is blocked. So "deny all other traffic" needs no rule of its own.

### Create the policy
```bash
kubectl apply -f - <<'EOF'
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: allow-traffic
  namespace: networking
spec:
  podSelector:
    matchLabels:
      app: web
  policyTypes:
  - Ingress
  ingress:
  - from:
    - podSelector:
        matchLabels:
          tier: frontend
    ports:
    - protocol: TCP
      port: 80
EOF
```
The first `podSelector` names the Pods you protect, the second one the Pods that may come in. `ports` has no dash in front of it, because it belongs to the same rule as `from`: the right label **and** the right port.

### Check your work
The setup has created a Pod for each case, so you can try it out:
```bash
kubectl wait --for=condition=Ready pod --all -n networking --timeout=120s
WEB_IP=$(kubectl get pod web-pod -n networking -o jsonpath='{.status.podIP}')
kubectl exec frontend-pod -n networking -- wget -qO- -T 5 "http://$WEB_IP" | head -n 4
kubectl exec other-pod -n networking -- wget -qO- -T 5 "http://$WEB_IP"
```
`frontend-pod` gets the start page of nginx. `other-pod` gets an error from `wget`, and that's what you want to see. If it still gets the page, wait a few seconds until the policy is active and try again.

### Good to know
- The NetworkPolicy page in the documentation has a full example. Copy it and delete what you don't need, that's quicker than typing it.

## Question 17: Create a ClusterIP service named 'internal-app' in namespace 'networking' that routes traffic to pods with label 'app=backend' on port 8080, exposing the service on port 80

The Pods belong to a Deployment, so `kubectl expose` can build the Service and copy the selector for you. Watch the two ports: `port` is where the Service listens, `targetPort` is where the Pods should receive the traffic.

### Expose the Deployment
```bash
kubectl expose deployment backend-app --name=internal-app --port=80 --target-port=8080 -n networking
```
You don't need `--type`, because `ClusterIP` is the default. If you leave out `--target-port`, it gets the same value as `--port`, and that would be wrong here.

### Check your work
```bash
kubectl describe service internal-app -n networking
```
Compare four lines: `Selector: app=backend`, `Type: ClusterIP`, `Port: 80/TCP` and `TargetPort: 8080/TCP`. Under `Endpoints` you see the addresses of both Pods with `:8080`.

### Good to know
- Don't be surprised if a request to this Service is refused. The nginx in the test Pods listens on port 80, although the Deployment declares 8080. The question asks for 8080, and that is what counts.
- `kubectl create service clusterip` looks tempting, but it always sets the selector to `app=<name of the Service>`. You would have to correct it afterwards.

## Question 18: Create a NodePort service named public-web in namespace networking that will expose the web-frontend deployment to external users.

Three ports are involved: 80 on the Service, 8080 on the Pods, 30080 on every node. `kubectl expose` can set the first two but has no flag for the node port, so a short manifest is the direct way.

### Create the Service
```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Service
metadata:
  name: public-web
  namespace: networking
spec:
  type: NodePort
  selector:
    app: web-frontend
  ports:
  - protocol: TCP
    port: 80
    targetPort: 8080
    nodePort: 30080
EOF
```
The selector is the label of the Pods, which you can see with `kubectl get pods -n networking --show-labels`. If you leave out `nodePort`, Kubernetes picks a free number between 30000 and 32767.

### Check your work
```bash
kubectl rollout status deployment web-frontend -n networking --timeout=120s
kubectl get service public-web -n networking -o wide
kubectl get endpoints public-web -n networking
```
Look for the type `NodePort`, the ports `80:30080/TCP` and the selector `app=web-frontend`. The endpoints are three addresses that end in `:8080`.

### Good to know
- The Pods of this Deployment run a plain nginx, which listens on port 80. So nobody answers on 8080, even though the Service is what the question asks for. In a real cluster you would set `targetPort: 80`.
- Another way: `kubectl expose deployment web-frontend --name=public-web --type=NodePort --port=80 --target-port=8080 -n networking`, then change the node port with `kubectl edit`.

## Question 19: Create an Ingress resource named 'api-ingress' in namespace 'networking' that routes traffic from 'api.example.com' to the service 'api-service' on port 80

An Ingress maps a hostname and a path to a Service. `kubectl create ingress` can do that in one line, and saves you the deeply nested YAML.

### Create the Ingress
```bash
kubectl create ingress api-ingress -n networking --rule="api.example.com/*=api-service:80"
```
Read the rule as `host/path=service:port`. The `*` at the end turns the path into the type `Prefix`, so that `/users` and everything else is routed too. Without the star you would get `Exact`, and only the start page would work. Keep the quotes, or the shell may try to expand the star.

### Check your work
```bash
kubectl describe ingress api-ingress -n networking
```
```output
Rules:
  Host             Path  Backends
  ----             ----  --------
  api.example.com
                   /   api-service:80 (10.42.0.15:80,10.42.1.12:80)
```
The two addresses in brackets are the Pods behind the Service. If there is an error message instead, the name or the port of the Service is wrong.

### Good to know
- An Ingress must be in the same namespace as the Service it points to.
- `kubectl create ingress --help` shows examples for every kind of rule, also for TLS. You don't have to leave the terminal for that.

## Question 20: Create a simple Kubernetes Job named 'hello-job' that executes a command and completes

"Run only once" is the part to think about. A Job repeats a failed Pod up to six times, so you have to set `backoffLimit: 0`. The deadline goes on the Job, the restart policy on the Pod.

### Create the Job
`kubectl create job hello-job --image=busybox -n networking --dry-run=client -o yaml -- echo 'Hello from Kubernetes job!'` prints most of this. The two limits have to be added.
```bash
kubectl apply -f - <<'EOF'
apiVersion: batch/v1
kind: Job
metadata:
  name: hello-job
  namespace: networking
spec:
  backoffLimit: 0
  activeDeadlineSeconds: 30
  template:
    spec:
      restartPolicy: Never
      containers:
      - name: hello
        image: busybox
        command: ["echo", "Hello from Kubernetes job!"]
EOF
```
Pods have a field `activeDeadlineSeconds` too. Put it above `template`, otherwise you limit the Pod and not the Job.

### Check your work
```bash
kubectl wait --for=condition=complete job/hello-job -n networking --timeout=60s
kubectl logs job/hello-job -n networking
```
```output
Hello from Kubernetes job!
```

### Good to know
- The 30 seconds include the download of the image. If the Job fails with `DeadlineExceeded` on a slow connection, delete it and apply the manifest again. The image is on the node by then.
- The template of a Job can't be changed. After a mistake, delete the Job and create it again.

## Question 21: Work with the Open Container Initiative (OCI) format

OCI is a standard for how an image is stored: a folder `blobs` with the layers and an `index.json` that describes them. Since version 25, `docker save` writes this format by itself, but packed into a tar archive. The question wants the files in a directory, so you unpack it.

### Pull the image and create the directory
```bash
docker pull nginx:latest
mkdir -p /root/oci-images
```

### Save the image and unpack it
```bash
docker save nginx:latest | tar -xf - -C /root/oci-images
```
Without `-o`, `docker save` writes to standard output, and `tar` can read from there. That saves you a temporary file. `-C` tells `tar` where to unpack.

### Check your work
```bash
ls /root/oci-images
jq . /root/oci-images/index.json
```
You should see `blobs`, `index.json` and `oci-layout`. The index contains the name of the image, `docker.io/library/nginx:latest`.

### Good to know
- Save the image by its name, not by its ID. With an ID, the name is missing in the index, and the check looks for `nginx` there.
- If you leave the image as one `.tar` file in the directory, it doesn't count. The check needs the unpacked files.
