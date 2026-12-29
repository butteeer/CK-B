# CKA Practice Questions - Solutions

## Question 1: Repair name resolution in the cluster

The CoreDNS Pod is running, but its Service has no endpoints:

```bash
kubectl get pods -n kube-system --show-labels | grep coredns
kubectl get endpointslices -n kube-system -l kubernetes.io/service-name=kube-dns
kubectl get service kube-dns -n kube-system -o jsonpath='{.spec.selector}'
```

The Service selects `k8s-app=coredns`, but the Pod has the label `k8s-app=kube-dns`. Correct the selector:

```bash
kubectl patch service kube-dns -n kube-system -p '{"spec":{"selector":{"k8s-app":"kube-dns"}}}'
sleep 3
```

## Question 2: Get a Pod past its init container

```bash
kubectl logs deployment/ledger -n startup -c check-config
```

The init container needs `MODE=live`:

```bash
kubectl patch configmap ledger-config -n startup -p '{"data":{"MODE":"live"}}'
```

Environment variables are read when a container starts. The next retry would pick up the change, but a restart is faster:

```bash
kubectl rollout restart deployment ledger -n startup
kubectl rollout status deployment ledger -n startup --timeout=60s
```

## Question 3: Stop a container from being killed

The state of the container shows why it was stopped last time:

```bash
kubectl get pods -n imports
for i in $(seq 20); do
  reason=$(kubectl get pods -n imports -l app=importer -o jsonpath='{.items[0].status.containerStatuses[0].lastState.terminated.reason}')
  [ -n "$reason" ] && break
  sleep 3
done
echo "$reason" > /tmp/exam/importer/reason.txt
```

`OOMKilled` means that the container used more memory than its limit.

```bash
kubectl set resources deployment importer -n imports --requests=memory=64Mi --limits=memory=128Mi
kubectl rollout status deployment importer -n imports --timeout=60s
```

## Question 4: Expose an application by its port name

```bash
kubectl patch deployment catalog -n catalog -p '{"spec":{"template":{"spec":{"containers":[{"name":"nginx","ports":[{"name":"web","containerPort":80}]}]}}}}'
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
kubectl rollout status deployment catalog -n catalog --timeout=60s
```

With a port name, the application can later move to another port without a change to the Service.

## Question 5: Use a disk that belongs to one node

```bash
kubectl apply -f - <<'EOF'
apiVersion: storage.k8s.io/v1
kind: StorageClass
metadata:
  name: node-disk
provisioner: kubernetes.io/no-provisioner
volumeBindingMode: WaitForFirstConsumer
---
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
---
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
kubectl wait pod cache -n edge --for=condition=Ready --timeout=60s
```

Without the Pod, nothing happens to the claim. `WaitForFirstConsumer` leaves the choice of the node to the scheduler, and only then is a volume bound.

## Question 6: Let only the right tier through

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
sleep 5
```

Both selectors belong to the same list item, so both must match. With a dash in front of `podSelector` there would be two items, and either one would be enough.

## Question 7: Work with a resource type you do not know

```bash
kubectl get crd -o name | grep platform.example | cut -d/ -f2 > /tmp/exam/crd/name.txt
kubectl api-resources --api-group=platform.example
kubectl explain managedstore.spec
```

`kubectl explain` lists the fields `engineType`, `memberCount` and `volumeSize`.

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

## Question 8: Combine settings and a password in one folder

A folder can only be mounted from one volume. The type `projected` combines a ConfigMap and a Secret in one, and `items` sets the file name for each key.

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
kubectl wait pod reader -n combined --for=condition=Ready --timeout=60s
```

## Question 9: Give a new colleague access with a certificate

```bash
cd /tmp/exam/mira
kubectl apply -f - <<EOF
apiVersion: certificates.k8s.io/v1
kind: CertificateSigningRequest
metadata:
  name: mira
spec:
  request: $(base64 -w0 < mira.csr)
  signerName: kubernetes.io/kube-apiserver-client
  usages:
    - client auth
EOF
kubectl certificate approve mira
sleep 3
kubectl get csr mira -o jsonpath='{.status.certificate}' | base64 -d > mira.crt
```

The user name comes from the `CN` of the certificate. Now give it permissions:

```bash
kubectl create role deployment-viewer -n team-a --verb=get,list --resource=deployments.apps
kubectl create rolebinding mira-deployments -n team-a --role=deployment-viewer --user=mira
kubectl auth can-i list deployments -n team-a --as=mira
```

## Question 10: Send two paths to two applications

```bash
kubectl apply -f - <<'EOF'
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: store
  namespace: store
spec:
  ingressClassName: traefik
  rules:
    - host: store.example
      http:
        paths:
          - path: /api
            pathType: Prefix
            backend:
              service:
                name: api
                port:
                  number: 80
          - path: /
            pathType: Prefix
            backend:
              service:
                name: front
                port:
                  number: 80
EOF
```

Test it through the Ingress controller:

```bash
sleep 5
kubectl exec client -n store -- wget -q -O - --header 'Host: store.example' http://traefik.kube-system/api
```

## Question 11: Run an agent on every node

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
kubectl rollout status daemonset node-agent -n agents --timeout=60s
```

## Question 12: Rescue the data of a deleted claim

A released volume still refers to its old claim. Remove this reference:

```bash
kubectl get pv billing-data -o jsonpath='{.spec.claimRef}'
kubectl patch pv billing-data --type=json -p '[{"op":"remove","path":"/spec/claimRef"}]'
```

The volume is `Available` now. `volumeName` makes sure that the new claim gets this one:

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
sleep 5
```

## Question 13: Undo a failed release

```bash
kubectl rollout history deployment portal -n release
kubectl rollout undo deployment portal -n release
kubectl patch deployment portal -n release -p '{"spec":{"strategy":{"rollingUpdate":{"maxSurge":1,"maxUnavailable":0}}}}'
kubectl rollout status deployment portal -n release --timeout=60s
```

## Question 14: Keep a volume when its claim is deleted

The reclaim policy of an existing volume is a field of the PersistentVolume, not of the claim:

```bash
volume=$(kubectl get pvc books -n accounts -o jsonpath='{.spec.volumeName}')
kubectl patch pv "$volume" -p '{"spec":{"persistentVolumeReclaimPolicy":"Retain"}}'
kubectl get pv "$volume"
```

A StorageClass only decides about volumes that are created later:

```bash
kubectl get storageclass local-path -o yaml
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

## Question 15: Bind a claim to an existing volume

Compare the claim with the volume:

```bash
kubectl get pv archive-disk
kubectl describe pvc records -n archive
```

The claim asks for `5Gi` and `ReadWriteMany`. The volume offers `2Gi` and `ReadWriteOnce`. These fields of a claim cannot be changed, so replace it:

```bash
kubectl delete pvc records -n archive
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: records
  namespace: archive
spec:
  accessModes: ["ReadWriteOnce"]
  storageClassName: manual
  volumeName: archive-disk
  resources:
    requests:
      storage: 2Gi
EOF
kubectl rollout status deployment records -n archive --timeout=90s
```

## Question 16: Scale up quickly and down slowly

`kubectl autoscale` cannot set the scaling rules, so write a manifest. `kubectl explain hpa.spec.behavior --recursive` shows the fields:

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

## Question 17: Repair an autoscaler that does nothing

The conditions and events of the autoscaler name the causes one after the other:

```bash
kubectl describe hpa thumbnails -n media | tail -15
```

First, it looks for a Deployment called `thumbnail`, which does not exist:

```bash
kubectl patch hpa thumbnails -n media -p '{"spec":{"scaleTargetRef":{"name":"thumbnails"}}}'
```

Second, a utilization in percent needs a CPU request to compare with:

```bash
kubectl set resources deployment thumbnails -n media --requests=cpu=50m
kubectl rollout status deployment thumbnails -n media --timeout=60s
kubectl get hpa thumbnails -n media
```

## Question 18: Forward a zone to another DNS server

Find the address of the company's DNS server. CoreDNS has to forward to an address, because it cannot look up a Service name with itself:

```bash
address=$(kubectl get service corp-dns -n corp -o jsonpath='{.spec.clusterIP}')
```

Add a second server block below the existing one with `kubectl edit configmap coredns -n kube-system`:

```
corp.example:53 {
    errors
    cache 30
    forward . <address>
}
```

The same as one command:

```bash
kubectl get configmap coredns -n kube-system -o json \
  | jq --arg address "$address" '.data.Corefile += "\ncorp.example:53 {\n    errors\n    cache 30\n    forward . \($address)\n}\n"' \
  | kubectl apply -f -
kubectl rollout restart deployment coredns -n kube-system
kubectl rollout status deployment coredns -n kube-system --timeout=90s
kubectl exec probe -n corp -- nslookup intranet.corp.example
```

## Question 19: Give a server outside the cluster a Service name

Kubernetes only creates endpoints for a Service with a selector. For this one, you write the EndpointSlice yourself. The label `kubernetes.io/service-name` connects the two:

```bash
address=$(cat /tmp/exam/database/address.txt)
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
  - addresses: ["$address"]
EOF
sleep 2
kubectl exec client -n orders -- wget -T 3 -qO- http://legacy-db:5432
```

The port must have the same name in both objects.

## Question 20: Give every Pod of a StatefulSet its own name

The StatefulSet names the Service that gives its Pods their names:

```bash
kubectl get statefulset members -n raft -o jsonpath='{.spec.serviceName}{"\n"}'
kubectl get services -n raft
```

There is no Service `peers`. It has to be headless, which means that its `clusterIP` is `None`:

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
sleep 6
kubectl exec probe -n raft -- nslookup members-1.peers.raft.svc.cluster.local
```

## Question 21: Find out why every third request fails

The Service has three endpoints, but the Deployment `cart` only has two Pods:

```bash
kubectl get endpointslices -n storefront -l kubernetes.io/service-name=cart
kubectl get pods -n storefront -o wide --show-labels
```

The third one belongs to `cart-import`. It has the label `app=cart` too, but nothing listens on port 80 there. Make the selector more precise:

```bash
kubectl patch service cart -n storefront -p '{"spec":{"selector":{"app":"cart","part":"web"}}}'
sleep 2
```

## Question 22: Repair an Ingress that answers with errors

```bash
kubectl get ingressclass
kubectl get service blog -n blog
kubectl describe ingress blog -n blog
```

There are three mistakes:

- The class `nginx` does not exist here. The controller is `traefik`.
- The Service listens on port `8080`, not `80`.
- `Exact` only matches the start page. `Prefix` also matches everything below it.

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
sleep 3
```

## Question 23: Close a gap in a NetworkPolicy

In the list `from`, the two selectors are separate entries. A connection is allowed when one of them matches. Both conditions have to be in the same entry, so there is only one dash:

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
  policyTypes: ["Ingress"]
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
sleep 3
```

## Question 24: Move an Ingress to the Gateway API

```bash
kubectl get ingress booking -n booking -o yaml
```

The host, the certificate and the port move to the Gateway. The paths move to the HTTPRoute. If two paths fit a request, the more specific one is used, no matter which comes first in the list:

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
---
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: booking
  namespace: booking
spec:
  parentRefs:
    - name: booking
  hostnames: ["booking.example"]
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

## Question 25: Send a few visitors to the new version

The weights only have to have the right proportion. A rule with a header match wins over one without:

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
  hostnames: ["radio.example"]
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

## Question 26: Bring a shop back online

Start with the Pods. Their events name the first problems:

```bash
kubectl get pods -n shop
kubectl get events -n shop --field-selector type=Warning
kubectl describe secret shop-db -n shop
```

- `shop-api` has a typo in the image tag. After that is repaired, it still does not start, because the Secret has a key `password`, not `pasword`.
- The readiness probe of `shop-web` asks port `8080`, but nginx listens on `80`.
- The Service `shop-api` sends requests to port `8081`.

```bash
kubectl set image deployment shop-api -n shop api=nginx:1.27-alpine
kubectl patch deployment shop-api -n shop -p '{"spec":{"template":{"spec":{"containers":[{"name":"api","env":[{"name":"DB_PASSWORD","valueFrom":{"secretKeyRef":{"name":"shop-db","key":"password"}}}]}]}}}}'
kubectl patch deployment shop-web -n shop -p '{"spec":{"template":{"spec":{"containers":[{"name":"web","readinessProbe":{"httpGet":{"path":"/","port":80}}}]}}}}'
kubectl patch service shop-api -n shop -p '{"spec":{"ports":[{"port":80,"targetPort":80}]}}'
kubectl rollout status deployment shop-api -n shop --timeout=60s
kubectl rollout status deployment shop-web -n shop --timeout=60s
sleep 2
```

## Question 27: Find out why a Deployment has no Pods

The Deployment itself does not start any Pods. That is the job of its ReplicaSet, so look at the events there:

```bash
kubectl describe replicaset -n render | tail -5
kubectl describe quota -n render
```

With a quota for memory, every container has to say how much it needs. `384Mi` for three Pods is `128Mi` each:

```bash
kubectl set resources deployment render -n render --requests=memory=128Mi --limits=memory=128Mi
kubectl rollout status deployment render -n render --timeout=60s
```

## Question 28: Find a place for a Pending Pod

The scheduler explains its decision in the events of the Pod:

```bash
kubectl get pods -n cache -o wide
kubectl describe pods -n cache | grep -A5 Events
kubectl get nodes -L memory -o custom-columns=NAME:.metadata.name,MEMORY:.metadata.labels.memory,TAINTS:.spec.taints[*].key
```

The two Pods must not share a node, and the second node with the label has the taint `reserved=database`. The Pods have to tolerate it:

```bash
kubectl patch deployment cache -n cache -p '{"spec":{"template":{"spec":{"tolerations":[{"key":"reserved","operator":"Equal","value":"database","effect":"NoSchedule"}]}}}}'
```

A rolling update first starts an additional Pod, and there is no third node for it. Delete the old Pods, so that the new ones get their place:

```bash
kubectl scale deployment cache -n cache --replicas=0
kubectl scale deployment cache -n cache --replicas=2
kubectl rollout status deployment cache -n cache --timeout=60s
```

## Question 29: Find out who blocks new Pods

The events of the ReplicaSet show that a webhook cannot be called:

```bash
kubectl describe replicaset -n intake | tail -4
kubectl get validatingwebhookconfigurations
kubectl get validatingwebhookconfiguration guard-image-check -o yaml
```

The API server has to ask the Service `image-check` before it accepts a Pod in this namespace. The Service does not exist any more, and with `failurePolicy: Fail` every Pod is refused. Remove the configuration:

```bash
kubectl delete validatingwebhookconfiguration guard-image-check
```

The ReplicaSet waits longer after each failure. A restart is faster:

```bash
kubectl rollout restart deployment intake -n intake
kubectl rollout status deployment intake -n intake --timeout=60s
```

## Question 30: Remove a namespace that will not go away

The conditions of the namespace name the type and the finalizer that are left:

```bash
kubectl get namespace old-project -o jsonpath='{range .status.conditions[*]}{.message}{"\n"}{end}'
kubectl get backupplans -n old-project -o yaml
```

A finalizer keeps an object until some program has cleaned up and removed the entry. That program is gone, so you have to do it:

```bash
kubectl patch backupplan nightly -n old-project --type=merge -p '{"metadata":{"finalizers":null}}'
kubectl wait namespace old-project --for=delete --timeout=60s
```

Do not remove the finalizer of the namespace itself. The object would stay behind, out of reach.

## Question 31: Find the Pod that uses the most memory

```bash
until kubectl top pods -n workers 2> /dev/null | grep -c worker- | grep -q 4; do sleep 3; done
kubectl top pods -n workers --sort-by=memory
```

The first line is the Pod with the highest usage:

```bash
pod=$(kubectl top pods -n workers --sort-by=memory --no-headers | head -1 | awk '{print $1}')
echo "$pod" > /tmp/exam/workers/pod.txt
kubectl scale deployment "${pod%-*-*}" -n workers --replicas=0
```

## Question 32: Read the logs of a container that crashed

The column `RESTARTS` and the description of the Pod show which container was restarted. `--previous` prints the log of the run before:

```bash
kubectl describe pod exporter -n exports | grep -E '^  [a-z]+:|Restart Count|Exit Code'
kubectl logs exporter -n exports -c uploader --previous | tail -1 > /tmp/exam/exports/crash.txt
kubectl logs exporter -n exports -c app | grep WARN > /tmp/exam/exports/warnings.txt
```

## Question 33: Repair a kubeconfig file

```bash
export FILE=/tmp/exam/kubeconfig/ops.yaml
kubectl config view --kubeconfig=$FILE
kubectl config view --minify -o jsonpath='{.clusters[0].cluster.server}{"\n"}'
```

- `current-context` names a context that does not exist.
- The context uses the user `ops-user`, but the file only has `ops-admin`.
- The API server listens on port `6443`, not `6444`.

```bash
kubectl config use-context ops --kubeconfig=$FILE
kubectl config set-context ops --user=ops-admin --kubeconfig=$FILE
server=$(kubectl config view --minify -o jsonpath='{.clusters[0].cluster.server}')
kubectl config set-cluster practice --server="$server" --kubeconfig=$FILE
kubectl --kubeconfig=$FILE get nodes
```

## Question 34: Renew the certificate that expires first

```bash
cd /tmp/exam/pki
for cert in *.crt; do echo "$cert $(openssl x509 -in $cert -noout -enddate)"; done
```

`-checkend` tells if a certificate is still valid after a number of seconds:

```bash
for cert in *.crt; do openssl x509 -in $cert -noout -checkend $((30 * 86400)) > /dev/null || name=${cert%.crt}; done
echo "$name.crt" > expires.txt
```

Turn the old certificate back into a signing request, which keeps the subject and the names, and sign it again:

```bash
openssl x509 -x509toreq -in $name.crt -signkey $name.key -copy_extensions copy -out $name.csr
openssl x509 -req -in $name.csr -CA ca.crt -CAkey ca.key -days 365 -copy_extensions copy -out $name.crt
openssl x509 -in $name.crt -noout -subject -enddate -ext subjectAltName
```

On a kubeadm cluster, `kubeadm certs check-expiration` and `kubeadm certs renew` do this for the certificates of the cluster.

## Question 35: Undo a Helm upgrade and scale the release

```bash
helm history webshop -n webshop
helm get values webshop -n webshop --revision 1
helm get values webshop -n webshop --revision 2
```

Revision 2 has a typo in the image tag and has lost the greeting. Go back, and then change a single value. `--reuse-values` keeps the others. Without it, Helm would start from the values of the chart again:

```bash
helm rollback webshop 1 -n webshop
helm upgrade webshop /tmp/exam/helm/webshop -n webshop --reuse-values --set replicas=3
kubectl rollout status deployment webshop -n webshop --timeout=60s
```

## Question 36: Repair a Helm chart

```bash
helm template reports /tmp/exam/helm/reports || true
```

- `indent` also adds spaces to the first line, which already stands behind some. Use `nindent`, which starts a new line, and remove the space in front with `{{-`.
- The value is called `image.repository`, not `image.name`. An unknown value is empty, so the image would be `:1.27-alpine`.
- `PAGE_SIZE` is a number, but a ConfigMap only accepts text. `quote` adds the quotation marks.

```bash
cd /tmp/exam/helm/reports/templates
sed -i 's/{{ toYaml .Values.resources | indent 12 }}/{{- toYaml .Values.resources | nindent 12 }}/; s/.Values.image.name/.Values.image.repository/' deployment.yaml
sed -i 's/{{ $value }}/{{ $value | quote }}/' configmap.yaml
helm lint /tmp/exam/helm/reports
helm install reports /tmp/exam/helm/reports -n reports --set replicas=2
kubectl rollout status deployment reports -n reports --timeout=60s
```

## Question 37: Repair a Kustomize overlay

```bash
kubectl kustomize /tmp/exam/kustomize/overlays/production || true
```

- The path to the base starts in the folder of the overlay, so it is `../../base`.
- The patch names a Deployment `webserver`, but the base calls it `web`.

```bash
cd /tmp/exam/kustomize/overlays/production
sed -i 's/name: webserver/name: web/' replicas.yaml
cat > kustomization.yaml <<'EOF'
namespace: web-production
resources:
  - ../../base
patches:
  - path: replicas.yaml
images:
  - name: nginx
    newTag: 1.27-alpine
EOF
kubectl kustomize .
kubectl apply -k .
kubectl rollout status deployment web -n web-production --timeout=60s
```

## Question 38: Add your own resource type to the cluster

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
kubectl wait crd greenhouses.farm.example --for=condition=Established --timeout=30s
kubectl apply -f - <<'EOF'
apiVersion: farm.example/v1
kind: Greenhouse
metadata:
  name: north
  namespace: farm
spec:
  crop: tomato
EOF
kubectl get gh -n farm
```

## Question 39: Give an operator the rights it needs

```bash
kubectl logs deployment/notes-operator -n notes-system --tail=3
kubectl get clusterrole notes-operator -o yaml
kubectl api-resources | grep notes
```

- The type `notes` belongs to the API group `office.example`, not `notes.example`.
- Then the log shows that the operator may not create ConfigMaps. It only has `get` and `list`.

```bash
kubectl apply -f - <<'EOF'
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: notes-operator
rules:
  - apiGroups: ["office.example"]
    resources: ["notes"]
    verbs: ["get", "list"]
  - apiGroups: [""]
    resources: ["configmaps"]
    verbs: ["get", "list", "create"]
EOF
sleep 8
kubectl logs deployment/notes-operator -n notes-system --tail=3
kubectl get configmaps -n office
```

## Question 40: Back up etcd and restore a snapshot

```bash
cd /tmp/exam/etcd
export ETCDCTL_ENDPOINTS=https://127.0.0.1:2379 ETCDCTL_CACERT=pki/ca.crt ETCDCTL_CERT=pki/client.crt ETCDCTL_KEY=pki/client.key
etcdctl snapshot save backup.db
etcdutl snapshot status backup.db -w table
```

`etcdctl` talks to a running server. `etcdutl` works with files, and does not need one:

```bash
etcdutl snapshot restore yesterday.db --data-dir restored
sed -i 's#^DATA_DIR=.*#DATA_DIR=/tmp/exam/etcd/restored#' start-etcd.sh
./start-etcd.sh
etcdctl get --prefix /
```

On a kubeadm cluster, etcd is a static Pod. The paths of the certificates are in `/etc/kubernetes/manifests/etcd.yaml`, and there you also change the `hostPath` of the volume `etcd-data` to the new directory.

## Question 41: Update manifests from an older cluster

`kubectl api-resources` shows which versions the cluster offers:

```bash
kubectl api-resources | grep -E '^(cronjobs|poddisruptionbudgets|ingresses) '
```

For the CronJob and the PodDisruptionBudget, only the version changes. The Ingress also got a new structure, and `pathType` is required now. `kubectl explain ingress.spec.rules.http.paths --recursive` shows it.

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

## Question 42: Run a job on a schedule with clear rules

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
            - name: send
              image: busybox:1.36
              command: ["echo", "invoices sent"]
EOF
kubectl create job send-invoices-now -n invoices --from=cronjob/send-invoices
kubectl wait job send-invoices-now -n invoices --for=condition=Complete --timeout=60s
```

## Question 43: Try a new version on one Pod of a StatefulSet

With a `partition`, an update only reaches the Pods whose number is at least that high. Set it before you change the image:

```bash
kubectl patch statefulset broker -n broker -p '{"spec":{"updateStrategy":{"type":"RollingUpdate","rollingUpdate":{"partition":2}}}}'
kubectl set image statefulset broker -n broker broker=nginx:1.27-alpine
sleep 5
kubectl wait pod broker-2 -n broker --for=condition=Ready --timeout=60s
kubectl get pods -n broker -o custom-columns=NAME:.metadata.name,IMAGE:.spec.containers[0].image
```

When the new version works, set the partition to `0`, and the other Pods follow.

## Question 44: Start a helper before the application

`restartPolicy: Always` turns an init container into a sidecar. The next containers start as soon as its startup probe has succeeded:

```bash
kubectl patch deployment client -n gateway-client --patch-file /dev/stdin <<'EOF'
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
EOF
kubectl rollout status deployment client -n gateway-client --timeout=60s
kubectl get pods -n gateway-client
```

## Question 45: Place Pods without the scheduler

```bash
kubectl get pod report -n night -o jsonpath='{.spec.schedulerName}'
kubectl get pod report -n night -o json \
  | jq 'del(.spec.schedulerName, .status, .metadata.uid, .metadata.resourceVersion, .metadata.creationTimestamp)' > /tmp/exam-report.json
kubectl replace --force -f /tmp/exam-report.json
```

A Pod with a `nodeName` is already placed. The kubelet of that node simply starts it:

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
kubectl wait pod report direct -n night --for=condition=Ready --timeout=60s
```

## Question 46: Look into a container without a shell

`kubectl debug` adds a temporary container with tools to the running Pod. With `--target`, it sees the processes of the container `clock`. The files of a process are below `/proc/<pid>/root`:

```bash
kubectl debug clock -n minimal --image=busybox:1.36 --target=clock --container=tools -- cat /proc/1/root/state/session.txt
sleep 6
kubectl logs clock -n minimal -c tools > /tmp/exam/debug/code.txt
cat /tmp/exam/debug/code.txt
```

With `-it` and `sh` at the end instead of `cat`, you get a shell to look around.

## Question 47: Write down facts about the cluster

```bash
cd /tmp/exam/facts
kubectl get nodes --sort-by=.metadata.name -o jsonpath='{range .items[*]}{.metadata.name} {.status.nodeInfo.kubeletVersion}{"\n"}{end}' > nodes.txt
kubectl get pods -n gallery -o jsonpath='{range .items[*].spec.containers[*]}{.image}{"\n"}{end}' | sort -u > images.txt
kubectl get pods -n gallery --sort-by=.metadata.creationTimestamp -o name | tail -1 | cut -d/ -f2 > newest.txt
head *.txt
```

## Question 48: Switch all visitors to the new version at once

```bash
kubectl get pods -n forum --show-labels
kubectl patch service forum -n forum -p '{"spec":{"selector":{"app":"forum","color":"green"}}}'
sleep 2
kubectl exec client -n forum -- wget -qO- http://forum
kubectl scale deployment forum-blue -n forum --replicas=0
```

## Question 49: Let an application read its settings

```bash
kubectl logs deployment/flags -n flags --tail=2
kubectl describe role flags-reader -n flags
kubectl describe rolebinding flags-reader -n flags
```

- Resources always have their plural name in a Role: `configmaps`.
- The RoleBinding names the ServiceAccount `flags` in the namespace `default`, but the application uses the one in `flags`.

```bash
kubectl patch role flags-reader -n flags --type=json -p '[{"op":"replace","path":"/rules/0/resources","value":["configmaps"]}]'
kubectl patch rolebinding flags-reader -n flags --type=json -p '[{"op":"replace","path":"/subjects/0/namespace","value":"flags"}]'
kubectl auth can-i get configmap/flags-settings -n flags --as=system:serviceaccount:flags:flags
kubectl rollout status deployment flags -n flags --timeout=60s
```

## Question 50: Empty a node that refuses

```bash
kubectl get poddisruptionbudgets -A
kubectl patch poddisruptionbudget checkout -n checkout -p '{"spec":{"minAvailable":1}}'
kubectl drain k3d-cluster-agent-1 --ignore-daemonsets --delete-emptydir-data --timeout=120s
kubectl rollout status deployment checkout -n checkout --timeout=60s
kubectl get pods -A -o wide --field-selector spec.nodeName=k3d-cluster-agent-1
```

Now `drain` moves one Pod, waits until it is ready somewhere else, and then moves the other one. After the work, `kubectl uncordon` opens the node again.

## Question 51: Offer an application on an external address

```bash
kubectl expose deployment kiosk -n kiosk --type=LoadBalancer --port=8090 --target-port=80
kubectl patch service kiosk -n kiosk -p '{"spec":{"externalTrafficPolicy":"Local"}}'
kubectl wait service kiosk -n kiosk --for=jsonpath='{.status.loadBalancer.ingress}' --timeout=60s
kubectl get service kiosk -n kiosk
```

With the default `Cluster`, a node may pass a request on to another node, and then the application sees the address of the node.

## Question 52: Give a slow application time to start

```bash
kubectl describe pods -n slowstart | grep -E 'Liveness|Unhealthy|Killing'
```

As long as the startup probe has not succeeded, the other probes wait. 12 attempts every 5 seconds are 60 seconds:

```bash
kubectl patch deployment importer -n slowstart -p '{"spec":{"template":{"spec":{"containers":[{"name":"importer","startupProbe":{"httpGet":{"path":"/health","port":8080},"periodSeconds":5,"failureThreshold":12}}]}}}}'
kubectl rollout status deployment importer -n slowstart --timeout=90s
```

## Question 53: Give one Pod its own DNS settings

With `dnsPolicy: None`, the file `/etc/resolv.conf` of the Pod only gets what is in `dnsConfig`:

```bash
address=$(kubectl get service kube-dns -n kube-system -o jsonpath='{.spec.clusterIP}')
kubectl apply -f - <<EOF
apiVersion: v1
kind: Pod
metadata:
  name: resolver
  namespace: tools
spec:
  dnsPolicy: None
  dnsConfig:
    nameservers: ["$address"]
    searches: ["tools.svc.cluster.local"]
    options:
      - name: ndots
        value: "2"
  containers:
    - name: resolver
      image: busybox:1.36
      command: ["sleep", "86400"]
EOF
kubectl wait pod resolver -n tools --for=condition=Ready --timeout=60s
kubectl exec resolver -n tools -- cat /etc/resolv.conf
```

## Question 54: Replace one file without hiding the others

A volume that is mounted on a folder hides everything that the image has there. With `subPath`, only a single file is mounted:

```bash
kubectl patch deployment landing -n landing --type=json -p '[
  {"op": "replace", "path": "/spec/template/spec/containers/0/volumeMounts/0",
   "value": {"name": "page", "mountPath": "/usr/share/nginx/html/index.html", "subPath": "index.html"}}
]'
kubectl rollout status deployment landing -n landing --timeout=60s
sleep 2
```

A file that is mounted with `subPath` does not change by itself when the ConfigMap changes. The Pods have to be restarted.

## Question 55: Open the nodes after maintenance

```bash
kubectl get nodes
kubectl describe pods -n harbor | grep FailedScheduling | tail -1
kubectl get nodes -o custom-columns='NAME:.metadata.name,CLOSED:.spec.unschedulable,TAINTS:.spec.taints[*].key'
```

One node is closed with `cordon`, the other two have the taint `maintenance`. A minus sign at the end removes a taint:

```bash
kubectl uncordon k3d-cluster-agent-0
kubectl taint node k3d-cluster-agent-1 k3d-cluster-server-0 maintenance-
kubectl rollout status deployment harbor -n harbor --timeout=90s
```

## Question 56: Find out what the cluster is built on

```bash
cd /tmp/exam/parts
kubectl get node k3d-cluster-agent-0 -o jsonpath='{.status.nodeInfo.containerRuntimeVersion}' > runtime.txt
kubectl get storageclass -o jsonpath='{.items[?(@.metadata.annotations.storageclass\.kubernetes\.io/is-default-class=="true")].provisioner}' > storage.txt
```

`kubectl debug` starts a Pod on the node that has the file system of the node mounted at `/host`:

```bash
kubectl debug node/k3d-cluster-agent-0 --image=busybox:1.36 -- sh -c 'cat /host/var/lib/rancher/k3s/agent/etc/cni/net.d/*.conflist'
sleep 6
pod=$(kubectl get pods -o name | grep node-debugger | head -1)
kubectl logs $pod | jq -r '.plugins[0].type' > network.txt
kubectl delete $pod
head *.txt
```

## Question 57: Let a script sign in as a ServiceAccount

Get a token and the certificate of the cluster, and let `kubectl config` put the file together:

```bash
file=/tmp/exam/robot/report-bot.yaml
token=$(kubectl create token report-bot -n reporting --duration=8h)
server=$(kubectl config view --minify -o jsonpath='{.clusters[0].cluster.server}')
kubectl config view --raw --minify --flatten -o jsonpath='{.clusters[0].cluster.certificate-authority-data}' | base64 -d > /tmp/exam/robot/ca.crt

kubectl config set-cluster practice --kubeconfig=$file --server="$server" --certificate-authority=/tmp/exam/robot/ca.crt --embed-certs
kubectl config set-credentials report-bot --kubeconfig=$file --token="$token"
kubectl config set-context report-bot --kubeconfig=$file --cluster=practice --user=report-bot --namespace=reporting
kubectl config use-context report-bot --kubeconfig=$file

kubectl --kubeconfig=$file auth whoami
kubectl --kubeconfig=$file get configmaps
```

Without `--embed-certs`, the file only contains the path of the certificate and stops working on another machine.

## Question 58: Read what happened during the night

`--field-selector` picks the type, and `--sort-by` puts the events in order:

```bash
cat > /tmp/exam/events/warnings.sh <<'EOF'
kubectl get events -n night-shift --field-selector type=Warning --sort-by=.lastTimestamp
EOF
bash /tmp/exam/events/warnings.sh
```

The missing volume has the reason `FailedMount`. How often an event was counted is not part of the normal output:

```bash
kubectl get events -n night-shift --field-selector type=Warning -o custom-columns=POD:.involvedObject.name,REASON:.reason,COUNT:.count
echo packer-6d9f > /tmp/exam/events/volume.txt
echo sorter-58c7 > /tmp/exam/events/most.txt
```

`loader-7b44` has a higher count, but its events are of the type `Normal`.

## Question 59: Find out why a node does not come back

Read the errors in the log and compare the paths with the list of files:

```bash
cd /tmp/exam/depot-3
grep ' E ' kubelet.log
grep -E 'ca.crt|containerd.sock' files.txt config.yaml
```

- The certificate is in `/etc/kubernetes/pki/ca.crt`, not in `/etc/kubernetes/ca.crt`.
- The socket of containerd is `/run/containerd/containerd.sock`. The second mistake only shows up once the first one is out of the way.

```bash
sed -i 's#/etc/kubernetes/ca.crt#/etc/kubernetes/pki/ca.crt#; s#unix:///run/containerd.sock#unix:///run/containerd/containerd.sock#' config.yaml
cat config.yaml
```

On a real node, you would find the log with `journalctl -u kubelet`, change `/var/lib/kubelet/config.yaml`, and then run `systemctl restart kubelet`.

## Question 60: Repair the manifest of the scheduler

Each attempt in the log shows one mistake:

1. `--leader-elect` only accepts `true` or `false`.
2. The options name `/etc/kubernetes/scheduler.conf`, but the file is mounted as `schedule.conf`, so the container cannot see it.
3. The scheduler listens on port `10259`, and the probe asks port `10251`. The kubelet therefore restarts a healthy container.

```bash
cd /tmp/exam/scheduler
sed -i 's/--leader-elect=yes/--leader-elect=true/; s#/etc/kubernetes/schedule\.conf#/etc/kubernetes/scheduler.conf#; s/port: 10251/port: 10259/' kube-scheduler.yaml
cat kube-scheduler.yaml
```

On a real control plane node, the kubelet notices a change in `/etc/kubernetes/manifests/` and restarts the static Pod by itself. If `kubectl` does not help, `crictl ps -a` and `crictl logs` show the container and its log.

## Question 61: Give a Service a second name with CoreDNS

The DNS server of the cluster is CoreDNS. It reads its configuration from the ConfigMap `coredns` in the namespace `kube-system`:

```bash
kubectl edit configmap coredns -n kube-system
```

Add one `rewrite` line to the existing server block `.:53`, for example below `ready`:

```
.:53 {
    errors
    health
    ready
    rewrite name shop.internal shop.dns-alias.svc.cluster.local
    ...
}
```

CoreDNS then treats a question for `shop.internal` as a question for the Service.

The same as one command:

```bash
kubectl get configmap coredns -n kube-system -o json \
  | jq '.data.Corefile |= sub("\n    ready\n"; "\n    ready\n    rewrite name shop.internal shop.dns-alias.svc.cluster.local\n")' \
  | kubectl apply -f -
```

Restart CoreDNS and test the old and the new name:

```bash
kubectl rollout restart deployment coredns -n kube-system
kubectl rollout status deployment coredns -n kube-system --timeout=90s
kubectl exec probe -n dns-alias -- nslookup shop.internal
kubectl exec probe -n dns-alias -- nslookup kubernetes.default.svc.cluster.local
```
