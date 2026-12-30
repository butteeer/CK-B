# Helm Basics Lab - Solutions

## Question 1: Verify Helm Installation

One command and a redirection. `>` writes the output into the file instead of showing it.

### Save the version
```bash
helm version > /tmp/exam/q1/helm-version.txt
```
Don't use `--short` here. The check looks for `version.BuildInfo`, and that is only in the long output.

### Check your work
```bash
cat /tmp/exam/q1/helm-version.txt
```
You see one line that starts with `version.BuildInfo{Version:"v3...`.

### Good to know
- You won't find a version of the server. Up to version 2, Helm had a server part in the cluster, called Tiller. Since version 3, there is only the client, so this one line is complete.

## Question 2: Add Bitnami Chart Repository

A chart is a package for Kubernetes, and a repository is a web server that offers charts. Helm only needs a name and the address.

### Add the repository
```bash
helm repo add bitnami https://charts.bitnami.com/bitnami
helm repo update
```
The name `bitnami` is your own short name for it. Later, you use it in front of the chart: `bitnami/nginx`.

`helm repo update` downloads the list of charts again. Right after `add`, it brings nothing new, but do it before you install something from a repository that you added weeks ago. Otherwise, you get an old version.

### Check your work
```bash
helm repo list
```
There is a line with `bitnami` and the address.

### Good to know
- In the exam, the address is in the question. If you need another one, look for it at [Artifact Hub](https://artifacthub.io).

## Question 3: Search for Nginx Chart

Helm has two search commands. `helm search repo` looks in the repositories you have added, `helm search hub` looks on the internet. You need the first one.

### Search and save the result
```bash
helm search repo bitnami/nginx > /tmp/exam/q3/nginx-charts.txt
```
This uses the repository from Question 2. If you get `no repositories configured`, add it first.

### Check your work
```bash
cat /tmp/exam/q3/nginx-charts.txt
```
The first line has the column names, and `bitnami/nginx` is below. `CHART VERSION` is the version of the package, `APP VERSION` the version of nginx in it. They have nothing to do with each other.

### Good to know
- Only the newest version is shown. `--versions` lists all of them, and `helm install --version` takes an older one.

## Question 4: Install Nginx Chart with Custom Configuration

"Only modify the necessary values" means: leave the chart as it is and pass two settings with `--set`. To do that, you need their exact names.

### Look up the names
```bash
helm show values bitnami/nginx | grep -A 20 '^service:'
```
You find `type` and, a bit further down, `nodePorts` with `http` in it. In `--set`, you connect the levels with dots.

Look closely, because `ports.http` is there too. That's the port **inside** the cluster. The number 30080 is a node port: only 30000 to 32767 are allowed for those, and this tells you which field is meant.

### Install the chart
```bash
helm install web-server bitnami/nginx -n default \
  --set service.type=NodePort \
  --set service.nodePorts.http=30080
```
The order is: first the name of the release, then the chart. A release is one installation of a chart.

### Check your work
```bash
kubectl rollout status deployment web-server-nginx -n default --timeout=180s
helm list -n default
kubectl get service web-server-nginx -n default
```
The release is `deployed`, and `80:30080/TCP` is among the ports of the Service.

### Good to know
- Most charts don't complain about a misspelled setting. It just has no effect. So always check the result in the cluster.

## Question 5: List All Helm Releases

A release belongs to a namespace, and `helm list` only shows the current one. As with `kubectl`, `-A` stands for all namespaces.

### Save the list
```bash
helm list -A > /tmp/exam/q5/releases.txt
```

### Check your work
```bash
cat /tmp/exam/q5/releases.txt
```
`web-server` from Question 4 has to be in the list. There may be more in `kube-system`, because some clusters install their own parts with Helm.

### Good to know
- Helm 3 hides releases that are still being installed or uninstalled. If you miss one, try `helm list -A --all`.

## Question 6: Get Release Status and Manifests

`helm status` tells you how a release is doing. `helm get` shows you what Helm has stored about it, and the manifests are a part of that.

### Save both
```bash
helm status web-server -n default > /tmp/exam/q6/web-server-status.txt
helm get manifest web-server -n default > /tmp/exam/q6/web-server-manifests.txt
```
Helm fills the templates of the chart with your settings and sends the result to the cluster. `helm get manifest` shows exactly this result. It's the quickest way to find out what a chart has created.

### Check your work
```bash
head -n 6 /tmp/exam/q6/web-server-status.txt
grep '^kind:' /tmp/exam/q6/web-server-manifests.txt
```
The status says `STATUS: deployed`, and among the kinds there are `Deployment` and `Service`.

### Good to know
- `helm get values web-server` only shows the settings that you have changed.
- `helm template` creates the same manifests **before** the installation, without touching the cluster.

## Question 7: Upgrade Release with New Replica Count

You change a release with `helm upgrade`. The trap is what happens to the settings from the installation: as soon as you pass a new one, Helm forgets the old ones, unless you tell it to keep them.

### Upgrade the release
```bash
helm upgrade web-server bitnami/nginx -n default --reuse-values --set replicaCount=3
```
Without `--reuse-values`, you would get three replicas, but the Service would lose its type `NodePort` and the port 30080.

Don't use `kubectl scale` for this. The cluster would have three Pods, but Helm wouldn't know about it, and the next upgrade would set the number back.

### Check your work
```bash
kubectl rollout status deployment web-server-nginx -n default --timeout=180s
kubectl get pods -n default -l app.kubernetes.io/instance=web-server
helm history web-server -n default
kubectl get service web-server-nginx -n default
```
Three Pods are running, the history has a second revision, and the Service still is a `NodePort`.

### Good to know
- For more than two or three settings, a file is better: `helm upgrade ... -f values.yaml`. Then you don't have to remember what you passed the last time.

## Question 8: Create Custom Values File and Install Redis

Instead of many `--set` options, you write the settings into a file. The names have to match the chart, so look them up first.

### Look up the names
```bash
helm show values bitnami/redis | grep -nE '^(auth|master|replica):|^  (password|persistence|resources):'
```
The chart has separate settings for the main server (`master`) and its copies (`replica`). That's why `persistence` and `resources` appear several times, but never at the top level. If you write them at the top level, nothing happens, and you get no error.

### Write the file
```bash
cat > /tmp/exam/q8/redis-values.yaml <<'EOF'
auth:
  password: "password123"
master:
  persistence:
    enabled: true
  resources:
    limits:
      memory: 256Mi
      cpu: 100m
EOF
```

### Install the chart
```bash
helm install cache-db bitnami/redis -n default -f /tmp/exam/q8/redis-values.yaml
```

### Check your work
```bash
kubectl rollout status statefulset cache-db-redis-master -n default --timeout=240s
helm get values cache-db -n default
kubectl get pvc -n default -l app.kubernetes.io/instance=cache-db
kubectl get secret cache-db-redis -n default -o jsonpath='{.data.redis-password}' | base64 -d; echo
```
Redis is running, the master has a `Bound` volume claim, and the last command prints your password.

### Good to know
- `helm uninstall` leaves the volume claims of a StatefulSet behind, so that the data isn't lost. If you install Redis again with a different password, delete the old claims first.

## Question 9: Create a New Helm Chart

`helm create` gives you a complete, working chart with a Deployment and a Service. You only change two lines in `Chart.yaml`, the file that describes the chart.

### Create the chart
```bash
cd /home/candidate
helm create webapp
```
The folder is created where you are. The check looks for it in the home directory of `candidate`, so go there first.

### Change the two lines
```bash
sed -i 's/^description:.*/description: A simple web application/' webapp/Chart.yaml
sed -i 's/^appVersion:.*/appVersion: "1.2.3"/' webapp/Chart.yaml
```
There are two versions in this file. `version` belongs to the chart itself, `appVersion` to the application in it. Keep the quotes around `appVersion`. A value like `1.20` would otherwise be read as a number and become `1.2`.

### Check your work
```bash
grep -v '^#' webapp/Chart.yaml | grep .
helm lint webapp
```
You see both values, and `helm lint` reports `0 chart(s) failed`.

## Question 10: Package Chart and Create Local Repository

A chart repository is nothing special. It's a folder with the packages and a file `index.yaml`, and any web server can offer it.

### Build the package
```bash
cd /home/candidate
helm package webapp
mkdir -p /tmp/exam/q10/charts
mv webapp-*.tgz /tmp/exam/q10/charts/
```
The version from `Chart.yaml` becomes part of the file name: `webapp-0.1.0.tgz`.

### Create the index
```bash
helm repo index /tmp/exam/q10/charts
```
Helm only finds what is in this index. So move the package into the folder first, and create the index again whenever you add another one.

### Serve the folder and add it to Helm
```bash
nohup python3 -m http.server 8879 --directory /tmp/exam/q10/charts > /dev/null 2>&1 &
sleep 2
helm repo add localrepo http://localhost:8879
```
The `&` at the end starts the web server in the background, so you get your prompt back. With `nohup`, it keeps running when you close the terminal. It has to be running before you add the repository, because Helm downloads the index at once.

### Check your work
```bash
helm search repo localrepo
```
`localrepo/webapp` is in the list, with the versions `0.1.0` and `1.2.3`.

### Good to know
- `connection refused` means that the web server isn't running. `curl http://localhost:8879/index.yaml` shows whether it answers.

## Question 11: Roll Back a Release

Helm stores every revision of a release. So first look at the history, then go back to the number you want.

### Go back to the first revision
```bash
helm history web-server -n default
helm rollback web-server 1 -n default
```
Give the number. Without it, Helm goes back by one revision. That would be the same here, but not after a second upgrade.

### Check your work
```bash
kubectl rollout status deployment web-server-nginx -n default --timeout=180s
helm history web-server -n default
kubectl get deployment web-server-nginx -n default
```
The newest line in the history says `Rollback to 1`, and the Deployment has one replica again.

Don't be surprised by the revision number. It isn't `1` but one higher than before. A rollback is a new revision with the content of the old one, so you can undo it, too.

## Question 12: Debug a Problematic Release

Helm says that this release is `deployed`, and still nothing works. That isn't a contradiction. `deployed` only means that the cluster has accepted the manifests. Whether the Pods start, you have to find out with `kubectl`.

### Find the cause
```bash
helm status buggy-app -n default
kubectl get pods -n default -l app.kubernetes.io/instance=buggy-app
kubectl describe pods -n default -l app.kubernetes.io/instance=buggy-app | tail -n 8
```
The Pod is in `ErrImagePull` or `ImagePullBackOff`. The events at the end of `describe` name the image: `nginx:nonexistenttag`. Now look where it comes from:
```bash
helm get values buggy-app -n default --all
```
The tag is a setting of the chart, `image.tag`. So the template is fine, only the value is wrong.

### Write down what you found
```bash
cat > /tmp/exam/q12/diagnosis.txt <<'EOF'
Problem: the Pod of buggy-app can't start, because the image nginx:nonexistenttag does not exist.
Found with: helm status (deployed), kubectl describe pod (ErrImagePull), helm get values --all (image.tag).
Solution: set image.tag to an existing tag and upgrade the release.
EOF
```
Name the commands you used. The check looks for one like `helm status`, `helm get` or `kubectl describe`.

### Correct the value and upgrade
```bash
sed -i 's/tag: nonexistenttag/tag: 1.27-alpine/' /tmp/exam/q12/buggy-app/values.yaml
helm upgrade buggy-app /tmp/exam/q12/buggy-app -n default --wait --timeout 3m
```
You could also use `--set image.tag=1.27-alpine`. But then the wrong value stays in the chart, and the next person who installs it has the same problem.

### Check your work
```bash
kubectl rollout status deployment buggy-app -n default --timeout=60s
kubectl get pods -n default -l app.kubernetes.io/instance=buggy-app
helm list -n default
```
There is one Pod, it is `Running`, and the release has the revision 2.

### Good to know
- With `--wait`, Helm only reports success when the Pods are ready. If `helm install` had been called with it, the mistake would have been noticed at once.
- `helm template <chart>` or `--dry-run --debug` help with the other kind of problem, when the templates themselves are broken.
