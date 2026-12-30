# CKAD-002 Lab Answers

## Question 1: Core Concepts

A warm-up: one namespace, one Pod, two labels. `kubectl run` takes all labels in a single flag, separated by commas.

### Create the namespace and the Pod
```bash
kubectl create namespace core-concepts
kubectl run nginx-pod --image=nginx --labels=app=web,env=prod -n core-concepts
```
Don't put a space after the comma. The shell would cut the value there.

### Check your work
```bash
kubectl get pod nginx-pod -n core-concepts --show-labels
```
```output
NAME        READY   STATUS    RESTARTS   AGE   LABELS
nginx-pod   1/1     Running   0          10s   app=web,env=prod
```

### Good to know
- You forgot a label? `kubectl label pod nginx-pod env=prod -n core-concepts` adds it to the running Pod. You don't have to start again.

## Question 2: Multi-container Pods

Two containers share a folder through an `emptyDir` volume. The surprise is the mount path: `/var/log` isn't empty in the nginx image, and the volume hides what was there.

### Create the namespace
```bash
kubectl create namespace multi-container
```

### Create the Pod
```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: multi-container-pod
  namespace: multi-container
spec:
  containers:
  - name: main-container
    image: nginx
    command: ["sh", "-c", "mkdir -p /var/log/nginx && exec nginx -g 'daemon off;'"]
    volumeMounts:
    - name: log-volume
      mountPath: /var/log
  - name: sidecar-container
    image: busybox
    command: ['sh', '-c', 'while true; do echo $(date) >> /var/log/app.log; sleep 5; done']
    volumeMounts:
    - name: log-volume
      mountPath: /var/log
  volumes:
  - name: log-volume
    emptyDir: {}
EOF
```
nginx writes its logs to `/var/log/nginx`. After you mount the empty volume over `/var/log`, this folder is gone, and nginx stops with `open() "/var/log/nginx/error.log" failed`. The `command` of the main container creates the folder and then starts nginx as usual. The question doesn't mention it, and the points don't depend on it, but without it the container restarts forever.

### Check your work
```bash
kubectl wait --for=condition=Ready pod/multi-container-pod -n multi-container --timeout=120s
kubectl exec multi-container-pod -n multi-container -c main-container -- tail -n 2 /var/log/app.log
```
The Pod is `2/2`, and the main container can read the dates that the sidecar writes.

### Good to know
- With several containers in a Pod, `kubectl logs` and `kubectl exec` need `-c <container>`. Otherwise you get the first one.

## Question 3: Pod Design - Deployment & Service

Each object is simple. What takes care are the labels: `tier=frontend` has to be on the Deployment **and** on its Pods, and those are two different places in the YAML.

### Create the namespace and the Deployment
`kubectl create deployment` only sets the label `app`. Use it to generate the frame, then add `tier`.
```bash
kubectl create namespace pod-design
kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: frontend
  namespace: pod-design
  labels:
    app: frontend
    tier: frontend
spec:
  replicas: 3
  selector:
    matchLabels:
      app: frontend
      tier: frontend
  template:
    metadata:
      labels:
        app: frontend
        tier: frontend
    spec:
      containers:
      - name: nginx
        image: nginx:1.19.0
        ports:
        - containerPort: 80
EOF
```
The labels at the top belong to the Deployment, the ones below `template` to the Pods. The selector has to match the Pods, otherwise the API server refuses the Deployment.

### Expose it
```bash
kubectl expose deployment frontend --name=frontend-svc --port=80 --target-port=80 -n pod-design
```
`ClusterIP` is the default type. The selector is copied from the Deployment.

### Check your work
```bash
kubectl rollout status deployment frontend -n pod-design --timeout=120s
kubectl get deployment,pods -n pod-design --show-labels
kubectl get endpoints frontend-svc -n pod-design
```
Both labels show up on the Deployment and on all three Pods, and the Service has three addresses.

### Good to know
- `kubectl label deployment frontend tier=frontend` would only label the Deployment. The Pods get their labels from the template.
- If the namespace exists already, `AlreadyExists` is no problem. Question 8 uses the same one.

## Question 4: Configuration - ConfigMaps & Secrets

The ConfigMap goes into the Pod as environment variables, the Secret as files. For whole sets of variables there is `envFrom`, and that is what the question is after.

### Create the namespace, the ConfigMap and the Secret
```bash
kubectl create namespace configuration
kubectl create configmap app-config -n configuration \
  --from-literal=DB_HOST=mysql \
  --from-literal=DB_PORT=3306 \
  --from-literal=DB_NAME=myapp
kubectl create secret generic app-secret -n configuration \
  --from-literal=DB_USER=admin \
  --from-literal=DB_PASSWORD=s3cr3t
```

### Create the Pod
```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: app-pod
  namespace: configuration
spec:
  containers:
  - name: nginx
    image: nginx
    envFrom:
    - configMapRef:
        name: app-config
    volumeMounts:
    - name: secret-volume
      mountPath: /etc/app-secret
      readOnly: true
  volumes:
  - name: secret-volume
    secret:
      secretName: app-secret
EOF
```
Mind the spelling: a Secret volume has `secretName`, while `configMapRef` has `name`.

### Check your work
```bash
kubectl wait --for=condition=Ready pod/app-pod -n configuration --timeout=120s
kubectl exec app-pod -n configuration -- env | grep DB_
kubectl exec app-pod -n configuration -- ls /etc/app-secret
```
The first list has the three values of the ConfigMap, the second one the files `DB_PASSWORD` and `DB_USER`.

### Good to know
- Naming the keys one by one with `configMapKeyRef` works in the Pod, but the check only accepts `envFrom` here.

## Question 5: Observability - Probes & Resource Limits

Two probes and a `resources` block, all of them on the container. One detail isn't in the question: nginx has no page `/healthz`, so the liveness probe would fail and restart the container again and again. You have to give it that page.

### Create the namespace
```bash
kubectl create namespace observability
```

### Create the Pod
```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: probes-pod
  namespace: observability
spec:
  containers:
  - name: nginx
    image: nginx
    ports:
    - containerPort: 80
    lifecycle:
      postStart:
        exec:
          command: ["sh", "-c", "echo ok > /usr/share/nginx/html/healthz"]
    livenessProbe:
      httpGet:
        path: /healthz
        port: 80
      initialDelaySeconds: 10
      periodSeconds: 5
    readinessProbe:
      httpGet:
        path: /
        port: 80
      initialDelaySeconds: 5
      periodSeconds: 3
    resources:
      requests:
        cpu: 100m
        memory: 128Mi
      limits:
        cpu: 200m
        memory: 256Mi
EOF
```
`postStart` runs a command right after the container has started. Here it writes a small file that nginx then serves as `/healthz`. You get the points without it as well, but the Pod would never be stable.

### Check your work
Wait a moment. A failing liveness probe needs about 20 seconds until you notice it.
```bash
kubectl wait --for=condition=Ready pod/probes-pod -n observability --timeout=120s
sleep 25
kubectl get pod probes-pod -n observability
```
`1/1` and 0 restarts. If the restarts go up, `kubectl describe pod probes-pod -n observability` shows `Liveness probe failed: HTTP probe failed with statuscode: 404`.

### Good to know
- A liveness probe that is wrong does more harm than none at all, because it kills healthy containers. If Pods restart for no visible reason, look at this probe early.

## Question 6: Services - Different Service Types

One Deployment, three Services that all point to the same Pods. The label is the catch: the Deployment is called `web-app`, but the Pods should have `app=web`. `kubectl create deployment web-app` would label them `app=web-app`.

### Create the namespace and the Deployment
```bash
kubectl create namespace services
kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web-app
  namespace: services
spec:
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
        image: nginx:alpine
        ports:
        - containerPort: 80
EOF
```

### Create the ClusterIP and the LoadBalancer Service
```bash
kubectl expose deployment web-app --name=web-svc-cluster --port=80 -n services
kubectl expose deployment web-app --name=web-svc-lb --type=LoadBalancer --port=80 -n services
```

### Create the NodePort Service
`kubectl expose` can't set a certain node port, so this one comes from a manifest:
```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Service
metadata:
  name: web-svc-nodeport
  namespace: services
spec:
  type: NodePort
  selector:
    app: web
  ports:
  - port: 80
    targetPort: 80
    nodePort: 30080
EOF
```

### Check your work
```bash
kubectl rollout status deployment web-app -n services --timeout=120s
kubectl get services -n services -o wide
kubectl get endpoints -n services
```
All three have the selector `app=web`, the NodePort Service shows `80:30080/TCP`, and each one lists the same three addresses.

### Good to know
- The three types build on each other. A NodePort Service also has a cluster IP, and a LoadBalancer Service also has a node port.
- `web-svc-lb` may stay at `EXTERNAL-IP <pending>`. Port 80 of the nodes is already used by the ingress controller of this cluster. The Service is still correct.

## Question 7: State - PV, PVC, and StatefulApp

A chain of three: the PersistentVolume offers storage, the claim asks for it, the Pod uses the claim. For the claim to find **your** volume, you have to keep the default StorageClass out of it.

### Create the namespace and the volume
```bash
kubectl create namespace state
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: PersistentVolume
metadata:
  name: db-pv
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

### Create the claim
```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: db-pvc
  namespace: state
spec:
  storageClassName: ""
  volumeName: db-pv
  accessModes:
  - ReadWriteOnce
  resources:
    requests:
      storage: 500Mi
EOF
```
Without the line `storageClassName: ""`, the claim gets the default class, a brand new volume is created for it, and `db-pv` stays unused. The claim asks for 500Mi and gets the whole volume of 1Gi. That's normal, a volume can't be shared out in pieces.

### Create the database Pod
```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: db-pod
  namespace: state
spec:
  containers:
  - name: mysql
    image: mysql:5.7
    env:
    - name: MYSQL_ROOT_PASSWORD
      value: rootpassword
    - name: MYSQL_DATABASE
      value: mydb
    - name: MYSQL_USER
      value: myuser
    - name: MYSQL_PASSWORD
      value: mypassword
    volumeMounts:
    - name: db-storage
      mountPath: /var/lib/mysql
  volumes:
  - name: db-storage
    persistentVolumeClaim:
      claimName: db-pvc
EOF
```

### Check your work
```bash
kubectl wait --for=condition=Ready pod/db-pod -n state --timeout=300s
kubectl get pv db-pv
kubectl get pvc,pod -n state
```
The volume is `Bound` to `state/db-pvc`, and the Pod is `Running`.

### Good to know
- For real passwords you would use a Secret. The question asks for plain values, and the check reads them from the Pod.

## Question 8: Pod Design - CronJob

Everything except the deadline fits into one `kubectl create cronjob` command. "Deadline for the job to complete" is `activeDeadlineSeconds`, and it belongs to the Job inside the CronJob.

### Create the CronJob
```bash
kubectl create namespace pod-design
kubectl create cronjob backup-job --image=busybox --schedule="*/5 * * * *" --restart=OnFailure -n pod-design \
  -- sh -c 'echo Backup started: $(date); sleep 30; echo Backup completed: $(date)'
```
If you solved question 3 before, the namespace exists and the first command reports `AlreadyExists`. Carry on.

Use single quotes around the command. In double quotes, your own shell would replace `$(date)` right now, and every backup would report the same time.

### Add the deadline
```bash
kubectl patch cronjob backup-job -n pod-design \
  -p '{"spec":{"jobTemplate":{"spec":{"activeDeadlineSeconds":100}}}}'
```
There is a second field that sounds similar, `startingDeadlineSeconds`. That one is about how late a Job may start, not how long it may run.

### Check your work
```bash
kubectl get cronjob backup-job -n pod-design
kubectl create job backup-test --from=cronjob/backup-job -n pod-design
kubectl wait --for=condition=complete job/backup-test -n pod-design --timeout=90s
kubectl logs job/backup-test -n pod-design
kubectl delete job backup-test -n pod-design
```
Starting a run by hand saves you from waiting for the next five minutes. The log shows both lines, with 30 seconds between them.

## Question 9: Troubleshooting a Deployment

Don't work through the list of possible causes in the question. Ask the cluster, it tells you what is wrong.

### Find the cause
```bash
kubectl get deployment,pods -n troubleshooting
kubectl describe pods -n troubleshooting -l app=nginx
```
The Pod shows `ErrImagePull` or `ImagePullBackOff`, and the events say that `nginx:1.19-invalid-tag` can't be found. That rules out resources and network policies. Look at the first output again: the Deployment has only 1 replica, and it should have 3. So there are two things to fix.

### Fix the image and the replicas
```bash
kubectl set image deployment/broken-deployment nginx=nginx:1.19 -n troubleshooting
kubectl scale deployment broken-deployment --replicas=3 -n troubleshooting
```

### Check your work
```bash
kubectl rollout status deployment broken-deployment -n troubleshooting --timeout=120s
kubectl get pods -n troubleshooting
```
Three Pods, all of them `Running`.

### Good to know
- In a troubleshooting question, compare the numbers in the text with what you see. A second, quiet mistake is common.

## Question 10: Networking - NetworkPolicy

The policy selects the database and lists one rule for each direction. "Deny all other traffic" happens by itself, as soon as both directions are in `policyTypes`.

### Create the namespace and the Pods
```bash
kubectl create namespace networking
kubectl run secure-db --image=postgres:12 --labels=app=db --env=POSTGRES_PASSWORD=secret -n networking
kubectl run frontend --image=nginx --labels=role=frontend -n networking
kubectl run monitoring --image=nginx --labels=role=monitoring -n networking
```
The question doesn't say so, but PostgreSQL refuses to start without a password. That's what `--env` is for.

### Create the policy
```bash
kubectl apply -f - <<'EOF'
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: secure-db-policy
  namespace: networking
spec:
  podSelector:
    matchLabels:
      app: db
  policyTypes:
  - Ingress
  - Egress
  ingress:
  - from:
    - podSelector:
        matchLabels:
          role: frontend
    ports:
    - protocol: TCP
      port: 5432
  egress:
  - to:
    - podSelector:
        matchLabels:
          role: monitoring
    ports:
    - protocol: TCP
      port: 8080
EOF
```
The name of the policy is up to you. The database can open connections to the monitoring Pod only, so it can't even ask the DNS server. That is what "all other traffic" means.

### Check your work
Bash can open a connection without any extra tool, and that is enough to test the port:
```bash
kubectl wait --for=condition=Ready pod --all -n networking --timeout=180s
DB_IP=$(kubectl get pod secure-db -n networking -o jsonpath='{.status.podIP}')
kubectl exec frontend -n networking -- timeout 5 bash -c "</dev/tcp/$DB_IP/5432" && echo "frontend: open"
kubectl exec monitoring -n networking -- timeout 5 bash -c "</dev/tcp/$DB_IP/5432" || echo "monitoring: blocked"
```
Both messages should appear.

## Question 11: Security Context

The settings themselves are four lines. Then nginx has to survive them: it runs as a normal user and can't write to its own filesystem, so it needs writable volumes for its cache and its PID file.

### Create the namespace and the Pod
```bash
kubectl create namespace security
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: secure-app
  namespace: security
spec:
  securityContext:
    runAsUser: 1000
    runAsNonRoot: true
  containers:
  - name: nginx
    image: nginx:alpine
    securityContext:
      runAsUser: 1000
      runAsNonRoot: true
      readOnlyRootFilesystem: true
      capabilities:
        drop: ["ALL"]
    volumeMounts:
    - name: cache
      mountPath: /var/cache/nginx
    - name: run
      mountPath: /run
  volumes:
  - name: cache
    emptyDir: {}
  - name: run
    emptyDir: {}
EOF
```
There are two places called `securityContext`. The one of the Pod applies to all containers, the one of the container only to itself. Capabilities and the read-only filesystem exist only on the container. The user is checked in both places, so set it twice.

### Check your work
```bash
kubectl wait --for=condition=Ready pod/secure-app -n security --timeout=120s
kubectl exec secure-app -n security -- id -u
kubectl exec secure-app -n security -- touch /test
```
```output
1000
touch: /test: Read-only file system
...
```
The error of `touch` is good news, the filesystem is really read-only.

### Good to know
- If the Pod is in `CrashLoopBackOff`, read `kubectl logs secure-app -n security`. nginx names the folder it can't write to.

## Question 12: Docker Basics

Two files, one build, one container. Everything happens on the exam machine itself, the cluster isn't involved.

### Write the two files
```bash
cat > /tmp/Dockerfile <<'EOF'
FROM nginx:alpine
COPY index.html /usr/share/nginx/html/
EXPOSE 80
EOF
cat > /tmp/index.html <<'EOF'
<!DOCTYPE html>
<html>
<body>
<h1>Hello from CKAD Docker Question!</h1>
</body>
</html>
EOF
```

### Build the image and start the container
```bash
docker build -t my-nginx:v1 /tmp
docker run -d --name my-web -p 8080:80 my-nginx:v1
```
- `/tmp` at the end of the build is the folder that `COPY` takes its files from. Docker also looks there for the `Dockerfile`.
- `-p` is always `host:container`. The other way round you would publish port 8080 of the container, where nothing is listening.
- `-d` runs the container in the background, so your terminal stays free.

### Check your work
```bash
docker ps --filter name=my-web
sleep 2
curl -s localhost:8080
```
You get your own page back, with "Hello from CKAD Docker Question!".

### Good to know
- `EXPOSE` doesn't publish anything. It is a note for whoever uses the image. Only `-p` opens the port.

## Question 13: Jobs

Restart policy, backoff limit and deadline: the first belongs to the Pod, the other two to the Job. Put each one on the right level, and the rest is copying.

### Create the namespace and the Job
`kubectl create job data-processor --image=busybox -n jobs --dry-run=client -o yaml -- sh -c '...'` gives you the frame. The two limits have to be added by hand.
```bash
kubectl create namespace jobs
kubectl apply -f - <<'EOF'
apiVersion: batch/v1
kind: Job
metadata:
  name: data-processor
  namespace: jobs
spec:
  backoffLimit: 4
  activeDeadlineSeconds: 30
  template:
    spec:
      restartPolicy: Never
      containers:
      - name: data-processor
        image: busybox
        command: ['sh', '-c', 'for i in $(seq 1 5); do echo Processing item $i; sleep 2; done']
EOF
```
`backoffLimit` is the number of retries after a failure. `activeDeadlineSeconds` is the time for all attempts together, and it wins: after 30 seconds the Job is stopped, even if retries are left.

### Check your work
```bash
kubectl wait --for=condition=complete job/data-processor -n jobs --timeout=60s
kubectl logs job/data-processor -n jobs
```
```output
Processing item 1
Processing item 2
Processing item 3
Processing item 4
Processing item 5
```

### Good to know
- To change something in the template, delete the Job and create it again. Kubernetes doesn't allow it on an existing Job.

## Question 14: Init Containers

An init container has to finish successfully before the main container starts. Here it waits until the Service `myservice` has a DNS name. So the Pod hangs until you create the Service, and that is the idea.

### Create the namespace and the Service
A Service has no image. What the question means is an application with the image `nginx` and a Service in front of it:
```bash
kubectl create namespace init-containers
kubectl create deployment myservice --image=nginx -n init-containers
kubectl expose deployment myservice --port=80 -n init-containers
```
Without `--name`, the Service gets the name of the Deployment.

### Create the Pod
```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: app-with-init
  namespace: init-containers
spec:
  initContainers:
  - name: wait-for-service
    image: busybox
    command: ['sh', '-c', 'until nslookup myservice.init-containers.svc.cluster.local; do echo waiting for myservice; sleep 2; done']
    volumeMounts:
    - name: shared
      mountPath: /shared
  containers:
  - name: nginx
    image: nginx
    volumeMounts:
    - name: shared
      mountPath: /shared
  volumes:
  - name: shared
    emptyDir: {}
EOF
```
The question has the short name, `nslookup myservice`. With the current BusyBox image that never works: its `nslookup` tries the name with every search domain and reports an error as soon as one of them doesn't exist, even if it found the Service. The loop would run forever. The full name has only one possible answer, and the check accepts it.

### Check your work
```bash
kubectl wait --for=condition=Ready pod/app-with-init -n init-containers --timeout=120s
kubectl logs app-with-init -n init-containers -c wait-for-service
```
The Pod is `Running`, and the log of the init container ends with the address of `myservice`.

### Good to know
- A Pod in the status `Init:0/1` is waiting for its first init container. `kubectl logs` with `-c` and the name of that container tells you why.

## Question 15 - Helm Basics

Installing a chart prints some text at the end, the release notes. You don't have to catch them during the installation. Helm keeps them, and `helm get notes` prints them again.

### Add the repository
```bash
helm repo add bitnami https://charts.bitnami.com/bitnami
helm repo update
```

### Install the chart
```bash
helm install nginx-release bitnami/nginx -n helm-basics --create-namespace
kubectl rollout status deployment nginx-release -n helm-basics --timeout=300s
```
First comes the name of the release, then the chart. `--create-namespace` saves you the extra command.

### Save the release notes
```bash
helm get notes nginx-release -n helm-basics > /tmp/release-notes.txt
```

### Check your work
```bash
helm list -n helm-basics
kubectl get pods -n helm-basics
head -n 5 /tmp/release-notes.txt
```
The release is `deployed`, its Pod is `Running`, and the file starts with the name and version of the chart.

### Good to know
- `helm get` has more of these: `helm get values` for your settings and `helm get manifest` for the YAML that Helm has created. All of them need `-n`.

## Question 16: Health Checks

Three probes with the same request and different numbers. They have different jobs: the startup probe runs first and holds back the other two, readiness decides about traffic, liveness about restarts.

### Create the namespace and the Pod
```bash
kubectl create namespace health-checks
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: health-check-pod
  namespace: health-checks
spec:
  containers:
  - name: nginx
    image: nginx
    ports:
    - containerPort: 80
    startupProbe:
      httpGet:
        path: /
        port: 80
      initialDelaySeconds: 10
      periodSeconds: 3
      failureThreshold: 3
    livenessProbe:
      httpGet:
        path: /
        port: 80
      initialDelaySeconds: 15
      periodSeconds: 5
      failureThreshold: 3
    readinessProbe:
      httpGet:
        path: /
        port: 80
      initialDelaySeconds: 5
      periodSeconds: 3
      failureThreshold: 3
EOF
```
Write one probe, copy it twice and change the numbers. Compare them with the question at the end, that's where the mistakes happen.

### Check your work
```bash
kubectl wait --for=condition=Ready pod/health-check-pod -n health-checks --timeout=120s
kubectl describe pod health-check-pod -n health-checks | grep -E 'Liveness|Readiness|Startup'
```
```output
    Liveness:       http-get http://:80/ delay=15s timeout=1s period=5s #success=1 #failure=3
    Readiness:      http-get http://:80/ delay=5s timeout=1s period=3s #success=1 #failure=3
    Startup:        http-get http://:80/ delay=10s timeout=1s period=3s #success=1 #failure=3
```
`describe` puts all the numbers of a probe on one line, which is easier to compare than YAML.

### Good to know
- It takes a while until the Pod is ready. The first check of the startup probe comes after 10 seconds, and the others only start after it has succeeded.

## Question 17: Pod Lifecycle

Hooks are commands that Kubernetes runs at the beginning and at the end of a container. They belong to the container, under `lifecycle`. The grace period belongs to the Pod.

### Create the namespace and the Pod
```bash
kubectl create namespace pod-lifecycle
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: lifecycle-pod
  namespace: pod-lifecycle
spec:
  terminationGracePeriodSeconds: 30
  containers:
  - name: nginx
    image: nginx
    lifecycle:
      postStart:
        exec:
          command: ["sh", "-c", "echo 'Welcome to the pod!' > /usr/share/nginx/html/welcome.txt"]
      preStop:
        exec:
          command: ["sh", "-c", "sleep 10"]
EOF
```
You need `sh -c` because of the `>`. A hook doesn't run in a shell, so without it `>` would just be printed as text and no file would be written.

### Check your work
```bash
kubectl wait --for=condition=Ready pod/lifecycle-pod -n pod-lifecycle --timeout=120s
kubectl exec lifecycle-pod -n pod-lifecycle -- curl -s localhost/welcome.txt
```
```output
Welcome to the pod!
```

### Good to know
- The 30 seconds include the hook. After 10 seconds of `preStop`, nginx has 20 seconds left to stop before it is killed.
- If the `postStart` command fails, the container is killed and restarted. You find the reason in the events, not in the logs.

## Question 18: Custom Resource Definitions

First you teach the API server a new type, then you create an object of that type. The second step only works when the first one has been processed, so wait for it.

### Create the definition
Copy the example from the [documentation](https://kubernetes.io/docs/tasks/extend-kubernetes/custom-resources/custom-resource-definitions/) and change it. Its structure is the same every time.
```bash
kubectl create namespace crd-demo
kubectl apply -f - <<'EOF'
apiVersion: apiextensions.k8s.io/v1
kind: CustomResourceDefinition
metadata:
  name: applications.training.ckad.io
spec:
  group: training.ckad.io
  scope: Namespaced
  names:
    plural: applications
    singular: application
    kind: Application
  versions:
  - name: v1
    served: true
    storage: true
    schema:
      openAPIV3Schema:
        type: object
        properties:
          spec:
            type: object
            required: ["image", "replicas"]
            properties:
              image:
                type: string
              replicas:
                type: integer
EOF
kubectl wait --for=condition=Established crd/applications.training.ckad.io --timeout=60s
```
The name has to be `<plural>.<group>`. The question gives you both parts in it.

### Create the custom resource
```bash
kubectl apply -f - <<'EOF'
apiVersion: training.ckad.io/v1
kind: Application
metadata:
  name: my-app
  namespace: crd-demo
spec:
  image: nginx:1.19.0
  replicas: 3
EOF
```
`apiVersion` is put together from the group and the version of your definition. `replicas: "3"` with quotes would be refused, because the schema wants an integer.

### Check your work
```bash
kubectl get applications -n crd-demo
kubectl get application my-app -n crd-demo -o jsonpath='{.spec}{"\n"}'
```
```output
{"image":"nginx:1.19.0","replicas":3}
```

### Good to know
- No Pods appear, and that is correct. The API server only stores the object. It would take a controller, a program that watches such objects, to start anything.

## Question 19: Custom Column Output

`-o custom-columns` takes pairs of `TITLE:path`. The path is the same one you would follow in the YAML of a Pod. The difference between the two files is `[0]` for the first container and `[*]` for all of them.

### Write the first file
```bash
kubectl get pods -A \
  -o custom-columns='POD:.metadata.name,NAMESPACE:.metadata.namespace,IMAGE:.spec.containers[0].image' \
  > /tmp/pod-images.txt
```
`-A` stands for all namespaces. Without it you only get the Pods of `default`. Keep the titles in this order, the check looks for `POD`, `NAMESPACE` and `IMAGE` on the first line.

### Write the second file
```bash
kubectl get pods -A \
  -o custom-columns='POD:.metadata.name,NAMESPACE:.metadata.namespace,IMAGES:.spec.containers[*].image' \
  > /tmp/all-container-images.txt
```
When a path has several results, kubectl joins them with commas. That is exactly the format the question asks for.

### Check your work
```bash
head -n 5 /tmp/pod-images.txt
grep -E 'IMAGES|multi-container-pod' /tmp/all-container-images.txt
```
The line of the Pod in `custom-columns-demo` ends with `nginx:alpine,busybox:1.34`.

### Good to know
- If a column shows `<none>`, the path has a typo. kubectl doesn't report an error for that. Compare it with `kubectl get pod nginx-pod -n custom-columns-demo -o yaml`.

## Question 20: Pod Configuration

One Pod that gets its configuration in four ways: plain values, keys of a ConfigMap, keys of a Secret, and the ConfigMap as files. There's nothing difficult in it, but a lot of YAML. Create the sources first, then build the Pod piece by piece.

### Create the namespace, the ConfigMap and the Secret
The question only gives the names of the keys. The values are your choice.
```bash
kubectl create namespace pod-configuration
kubectl create configmap app-config -n pod-configuration \
  --from-literal=DB_HOST=db.example.com \
  --from-literal=DB_PORT=5432
kubectl create secret generic app-secret -n pod-configuration \
  --from-literal=API_KEY=my-api-key \
  --from-literal=API_SECRET=my-api-secret
```

### Create the Pod
```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: config-pod
  namespace: pod-configuration
spec:
  containers:
  - name: nginx
    image: nginx
    env:
    - name: APP_ENV
      value: production
    - name: DEBUG
      value: "false"
    - name: DB_HOST
      valueFrom:
        configMapKeyRef:
          name: app-config
          key: DB_HOST
    - name: DB_PORT
      valueFrom:
        configMapKeyRef:
          name: app-config
          key: DB_PORT
    - name: API_KEY
      valueFrom:
        secretKeyRef:
          name: app-secret
          key: API_KEY
    - name: API_SECRET
      valueFrom:
        secretKeyRef:
          name: app-secret
          key: API_SECRET
    volumeMounts:
    - name: config-volume
      mountPath: /etc/app-config
  volumes:
  - name: config-volume
    configMap:
      name: app-config
EOF
```
`"false"` needs quotes. Environment variables are always text, and without quotes the API server rejects the whole Pod. The same goes for numbers.

### Check your work
```bash
kubectl wait --for=condition=Ready pod/config-pod -n pod-configuration --timeout=120s
kubectl exec config-pod -n pod-configuration -- env | grep -E 'APP_ENV|DEBUG|DB_|API_'
kubectl exec config-pod -n pod-configuration -- ls /etc/app-config
```
Six variables, and two files called `DB_HOST` and `DB_PORT`.

### Good to know
- `envFrom` would be shorter, but the check looks for each key on its own. The question also says "with keys", which is a hint at `configMapKeyRef` and `secretKeyRef`.
