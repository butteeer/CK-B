# Docker Speed Run - Core Concepts: Solutions

## Question 1: Create and tag a Docker image

A tag is only a name that points to an image. So you build once and give the result a second name.

### Build the image and add the tag
```bash
cd /tmp/exam/q1
docker build -t docker-speedrun:v1 .
docker tag docker-speedrun:v1 docker-speedrun:latest
```
The dot at the end is the build context: the folder whose files `COPY` can use. If you forget it, the build doesn't start.

### Check your work
```bash
docker image ls docker-speedrun
```
Both tags have the same image ID. It is one image, and it takes up its space only once.

### Good to know
- `-t` can be used twice: `docker build -t docker-speedrun:v1 -t docker-speedrun:latest .` does all of it at once.
- `latest` doesn't move by itself. It's a tag like any other, and it's used when you give none.

## Question 2: Run a container with specific parameters

Each of the requirements is one flag of `docker run`. The only thing to remember is the order.

### Start the container
```bash
docker run -d --name web-server -p 8080:80 -e NGINX_HOST=localhost nginx:alpine
```
- `-p` takes the port of the host first and the port of the container second. The other way round, the container starts too, but nobody answers.
- All flags stand before the image. Whatever comes after the image is taken as the command for the container.

### Check your work
```bash
sleep 2
docker ps --filter name=web-server
docker exec web-server env | grep NGINX_HOST
curl -s http://localhost:8080 | grep title
```
The container is `Up`, the variable is there, and you get the welcome page of nginx.

### Good to know
- If the name is taken already, remove the old container with `docker rm -f web-server`.

## Question 3: Create and use a Docker volume

A volume lives outside of the container. That's why the file is still there after the container has finished its work, and that is what this question is about.

### Create the volume and write the file
```bash
docker volume create data-volume
docker run --name volume-test -v data-volume:/app/data alpine:latest \
  sh -c "echo 'Docker volumes test' > /app/data/test.txt"
```
- `>` only works in a shell, so the command needs `sh -c`. Without it, your own shell would create the file on the host.
- Don't use `--rm`. The container should exit, but it has to stay in the list so that it can be checked.

### Check your work
```bash
docker ps -a --filter name=volume-test
docker run --rm -v data-volume:/data alpine:latest cat /data/test.txt
```
The container shows `Exited (0)`. The second command reads the file in a completely new container, so it really comes from the volume.

## Question 4: Create a multi-stage Dockerfile

To compile a Go program you need the compiler, to run it you don't. A multi-stage build uses two images: the first one compiles, and only the finished program moves to the second one.

### Write the Dockerfile
```bash
cd /tmp/exam/q4
cat > Dockerfile <<'EOF'
FROM golang:1.17-alpine AS builder
WORKDIR /src
COPY main.go .
RUN CGO_ENABLED=0 go build -o /server main.go

FROM alpine:latest
COPY --from=builder /server /server
ENTRYPOINT ["/server"]
EOF
```
- Every `FROM` starts a new stage. Only the last one becomes the image. Nothing from the others gets into it, unless you copy it.
- `AS builder` gives the first stage a name, and `COPY --from=builder` takes a file out of it.
- `CGO_ENABLED=0` builds a program that needs no libraries from the system. It then runs in every image, no matter which one you choose for the final stage.

### Build the image
```bash
docker build -t multi-stage:latest .
```

### Check your work
```bash
docker image ls multi-stage
docker run -d --rm --name multi-stage-check multi-stage:latest
sleep 2
docker exec multi-stage-check wget -qO- http://localhost:8080; echo
docker rm -f multi-stage-check
```
The program answers with its greeting. The image is tiny compared to the one with the Go compiler, which has several hundred megabytes.

## Question 5: Configure Docker daemon with systemd cgroup driver

Linux limits CPU and memory with cgroups. The driver decides who manages them: Docker by itself (`cgroupfs`), or the init system (`systemd`). On a Kubernetes node, the container runtime and the kubelet have to use the same one.

### Look at the current setting
```bash
docker info | grep -i 'cgroup driver'
cat /etc/docker/daemon.json
```

### Change the file
```bash
cat > /etc/docker/daemon.json <<'EOF'
{
  "exec-opts": ["native.cgroupdriver=systemd"]
}
EOF
dockerd --validate --config-file=/etc/docker/daemon.json
```
There is no setting with the name "cgroup driver". It's an option for the program that runs the containers, so it belongs in `exec-opts`. Note the square brackets: it's a list.

`dockerd --validate` finds typing mistakes. Always run it before a restart, because Docker doesn't start with a broken file.

### Check your work
```bash
grep cgroupdriver /etc/docker/daemon.json
docker info | grep -i 'cgroup driver'
```
The file has the new driver. The second line still shows the old one, because Docker only reads the file when it starts.

### Good to know
- On a normal machine, `systemctl restart docker` comes next, and then `docker info` says `systemd`.
- Don't start `dockerd` by hand with this setting on the exam machine. Without systemd, Docker couldn't start any container, and you need it for the other questions.

## Question 6: Configure container logging

Without a limit, the log of a container grows until the disk is full. The driver `json-file` can rotate it, and you set that with `--log-opt`.

### Start the container
```bash
docker run -d --name logging-test \
  --log-driver json-file \
  --log-opt max-size=10m \
  --log-opt max-file=3 \
  nginx:alpine
```
When the file reaches 10 MB, Docker starts a new one. As soon as there would be more than three, it deletes the oldest. `max-size` is needed for that, `max-file` alone has no effect.

### Check your work
```bash
docker ps --filter name=logging-test
docker inspect logging-test --format '{{json .HostConfig.LogConfig}}'
```
```output
{"Type":"json-file","Config":{"max-file":"3","max-size":"10m"}}
```

### Good to know
- You can't change the log settings of an existing container. Remove it and start it again.
- For all new containers, the same options go into `/etc/docker/daemon.json`.

## Question 7: Create a custom network and use container DNS

`app2` should reach `app1` by its name. That only works in a network of your own: there, Docker runs a small DNS server for the containers. In the default network, only IP addresses work.

### Create the network
```bash
docker network create --subnet 172.18.0.0/16 app-network
```
`bridge` is the default type, so you don't need `--driver`. If you get the error that the address range overlaps, another network uses it already. `docker network ls` helps you find it.

### Start both containers
```bash
docker run -d --name app1 --network app-network alpine sleep infinity
docker run --name app2 --network app-network alpine ping -c 3 app1
```
- A container runs as long as its command. `alpine` has nothing to do by default and would exit at once, so `app1` gets `sleep infinity`.
- `app2` runs in the foreground here. You see the answers directly, and the command returns when the three pings are done.

### Check your work
```bash
docker ps -a --filter name=app
docker logs app2
docker network inspect app-network --format '{{(index .IPAM.Config 0).Subnet}}'
```
`app1` is still running, `app2` shows `Exited (0)`, and its log reports `3 packets received`.

### Good to know
- If the machine itself has an address that begins with `172.18.`, it loses its connection to the internet as long as this network exists. If later downloads hang, remove it with `docker rm -f app1 app2` and `docker network rm app-network`.

## Question 8: Implement Docker healthchecks

Docker only sees whether a process is running, not whether it answers. A healthcheck is a command that Docker runs in the container again and again. If it ends with 0, the container is healthy.

### Write the Dockerfile
```bash
cd /tmp/exam/q8
cat > Dockerfile <<'EOF'
FROM nginx:alpine
RUN apk add --no-cache curl
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 CMD curl -f http://127.0.0.1/ || exit 1
EOF
```
- The command runs **inside** the container, so `curl` has to be in the image. `apk add` makes sure of that.
- `-f` matters. Without it, `curl` is content with an error page, and a broken server counts as healthy.
- Leave the four options in one line with `HEALTHCHECK`. The check of this question reads the file line by line.
- `CMD` in this line belongs to the healthcheck. The start command of nginx comes from the base image and stays the same.

### Build and run it
```bash
docker build -t healthy-nginx .
docker run -d --name healthy-app healthy-nginx
```

### Check your work
The first check only runs after a while, so the container is `starting` in the beginning:
```bash
for i in $(seq 40); do
  STATUS=$(docker inspect healthy-app --format '{{.State.Health.Status}}')
  [ "$STATUS" = healthy ] && break
  sleep 1
done
echo "$STATUS"
```
After about half a minute at most, it says `healthy`.

### Good to know
- `docker inspect healthy-app --format '{{json .State.Health}}'` shows the output of the last checks. That's where you look when a container is `unhealthy`.
- Kubernetes ignores `HEALTHCHECK`. There, you use probes.

## Question 9: Work with OCI image manifests

An image name can stand for several images, one for each platform. The manifest is the list of them. Docker reads it from the registry without downloading the image.

### Save the manifest
```bash
cd /tmp/exam/q9
docker manifest inspect nginx:1.21.0 > manifest.json
head -n 20 manifest.json
```

### Extract the platforms
Every entry has a block `platform`. `jq` takes only this part:
```bash
jq '.manifests[].platform' manifest.json > platforms.txt
```
Keep the names of the fields, `architecture` and `os`, in the file. The check looks for them, so a short list like `linux/amd64` would not be enough.

### Check your work
```bash
jq -r '.manifests[].platform | .os + "/" + .architecture + (if .variant then "/" + .variant else "" end)' manifest.json
grep -c architecture platforms.txt
```
You see a list with `linux/amd64`, `linux/arm64/v8` and others. The number below is the number of platforms.

### Good to know
- `docker pull` isn't needed. It would only load the image for your own platform and doesn't show you the list.

## Question 10: Set container resource limits

Two flags of `docker run` set the limits, and the stress test is the command after the image. The image exists already on this machine, and its start command is `stress-ng`.

### Start the container
```bash
docker run -d --name limited-resources --cpus 0.5 --memory 256m stress --cpu 1
```
There are two similar options in this line. `--cpus 0.5` before the image is the limit of Docker. `--cpu 1` after the image goes to the stress program, which then keeps one CPU busy.

### Check your work
```bash
docker inspect limited-resources --format '{{.State.Status}} {{.HostConfig.NanoCpus}} {{.HostConfig.Memory}}'
docker stats --no-stream limited-resources
```
```output
running 500000000 268435456
...
```
500 million "nano CPUs" are half a CPU, and the memory is in bytes. In `docker stats`, the container wants a whole CPU, but only gets about 50%.

### Good to know
- What happens at the limit is different. With CPU, the program just becomes slower. With memory, the kernel ends it, and the container has the exit code 137.

## Question 11: Create a Docker Compose configuration

A Compose file has the same settings as `docker run`, but for several containers at once. There are three blocks at the top level: `services`, `networks` and `volumes`. You define a network or a volume there, and then **use** it in the service.

### Write the file
```bash
cd /tmp/exam/q11
cat > docker-compose.yml <<'EOF'
version: "3.8"

services:
  web:
    image: nginx:alpine
    ports:
      - "8081:80"
    networks:
      - app-network

  db:
    image: postgres:13
    environment:
      POSTGRES_USER: appuser
      POSTGRES_PASSWORD: apppassword
      POSTGRES_DB: app
    volumes:
      - db-data:/var/lib/postgresql/data
    networks:
      - app-network

networks:
  app-network:

volumes:
  db-data:
EOF
```
- `/var/lib/postgresql/data` is the folder where this image keeps its database. If you mount the volume somewhere else, everything runs, but the data is lost with the container.
- `POSTGRES_PASSWORD` is required. Without it, PostgreSQL doesn't start.
- `app-network:` and `db-data:` with nothing behind them are complete. They get the default settings.
- `version` is needed by the old `docker-compose` on this machine, and the check looks for it. The new `docker compose` ignores it.

### Start the services
```bash
docker-compose up -d
```

### Check your work
```bash
sleep 5
docker-compose ps
curl -s http://localhost:8081 | grep title
```
Both services are `Up`, and nginx answers on port 8081.

### Good to know
- If `db` isn't running, read `docker-compose logs db`.
- `docker-compose down` removes the containers and keeps the volume. Only with `-v` is the data gone too.

## Question 12: Analyze a Docker image

Everything you need is stored in the image, except for one thing: an image doesn't remember the name of its base image. You have to conclude it from the history.

### Look at the image
```bash
docker image inspect webapp:latest --format '{{json .Config}}' | jq .
docker history webapp:latest
docker image inspect webapp:latest --format '{{.Config.Env}}' | grep -o 'NODE_VERSION=[0-9.]*'
```
The history is read from the bottom to the top. At the bottom is the first layer with the files of Alpine Linux, then comes Node.js, and at the top are the steps of the application. Together with `NODE_VERSION=14...`, you get the base image `node:14-alpine`.

### Write the report
```bash
show() { docker image inspect webapp:latest --format "$1"; }
cat > /tmp/exam/q12/image-report.txt <<EOF
Base image: node:14-alpine
Number of layers: $(show '{{len .RootFS.Layers}}')
Exposed ports: $(show '{{json .Config.ExposedPorts}}')
Environment variables: $(show '{{json .Config.Env}}')
Entrypoint: $(show '{{json .Config.Entrypoint}}')
Command: $(show '{{json .Config.Cmd}}')
EOF
```
- `RootFS.Layers` counts the real layers. The number of lines in `docker history` is higher, because `ENV` or `CMD` don't add any files.
- The program that starts is made of two parts, the entrypoint and the command. The command alone would be `node index.js`. The entrypoint is a small script from the Node image that starts it.

You can also read the values above and type the report by hand.

### Check your work
```bash
cat /tmp/exam/q12/image-report.txt
```
All six lines have a value, for example the port `3000/tcp`.

## Question 13: Troubleshoot a container

The container is `Up`, so the process is alive. What it's doing you only find out from its log. That's the first place to look.

### Find the cause
```bash
docker logs --tail 4 broken-container
docker exec broken-container ls -la /app
docker exec broken-container cat /app/app.js
```
The log says that `/app/config.json` can't be opened, and the folder confirms that it isn't there. The source code tells you what the program expects: any valid JSON will do. It also tries again every five seconds, so you don't have to restart it.

### Create the missing file
```bash
echo '{"environment": "production"}' > /tmp/exam/q13/config.json
docker cp /tmp/exam/q13/config.json broken-container:/app/config.json
```
`docker cp` copies a file from the host into the container. This way, you avoid the trouble with quotes inside of quotes that you get with `docker exec ... sh -c`.

### Write down what you found
```bash
cat > /tmp/exam/q13/diagnosis.txt <<'EOF'
Problem: the application can't start its server, because /app/config.json is missing.
Found with: docker logs (error message) and docker exec ls /app (file not there).
Solution: created a valid config.json and copied it into the container with docker cp.
EOF
```

### Check your work
```bash
sleep 6
docker logs --tail 2 broken-container
docker exec broken-container wget -qO- http://127.0.0.1:3000; echo
```
The log ends with `Server running on port 3000`, and the application answers.

### Good to know
- The file is only in this one container. If somebody creates it again from the image, the file is missing again. The lasting solution is to put it into the image or to mount it.

## Question 14: Create a Docker container with non-root user

If nothing else is said, a container runs as root. `USER` changes that, but only for everything that comes **after** it. So the order of the lines is important.

### Write the Dockerfile
```bash
cd /tmp/exam/q14
cat > Dockerfile <<'EOF'
FROM python:3.9-slim
RUN useradd --uid 1001 --create-home appuser
WORKDIR /app
COPY app.py .
USER appuser
ENTRYPOINT ["python", "-u", "app.py"]
EOF
```
- `useradd` needs root, so it comes before `USER`.
- The copied file belongs to root. `appuser` can read it, but not change it. For an application, that's exactly what you want, so don't use `chown` without a reason.
- `-u` makes Python write its output at once. Without it, `docker logs` stays empty until the program ends.

### Build and run it
```bash
docker build -t secure-app .
docker run -d --name secure-app secure-app
```

### Check your work
```bash
sleep 2
docker logs secure-app
```
The program itself reports `Running as user: 1001`. It ends after 30 seconds, so the container is `Exited (0)` later. That's fine.

### Good to know
- On Alpine images, the command is `adduser -D -u 1001 appuser`.
- In Kubernetes, `runAsNonRoot: true` needs a number to check. With `USER 1001` instead of the name, an image works there right away.

## Question 15: Optimize a Dockerfile

Three things are wrong with the old file. It copies everything before the installation, so every small change starts `npm install` again. It installs tools that nobody needs at runtime. And its base image is huge.

### Keep files out of the build
```bash
cd /tmp/exam/q15
cat > .dockerignore <<'EOF'
node_modules
tests
logs
README.md
EOF
```
Files in this list aren't even sent to Docker, so no `COPY` can take them.

### Rewrite the Dockerfile
```bash
cat > Dockerfile <<'EOF'
FROM node:14-alpine
WORKDIR /app
COPY package.json ./
RUN npm install --production && npm cache clean --force
COPY src ./src
ENV NODE_ENV=production PORT=3000
EXPOSE 3000
USER node
CMD ["node", "src/index.js"]
EOF
```
- Docker keeps the result of every line and uses it again until something has changed. `package.json` is copied alone, so a change in `src` no longer touches the installation.
- `--production` leaves out the `devDependencies`: here the test and lint tools, which make up a large part of the size. `nodemon` and `pm2` aren't needed to run the application either.
- `npm cache clean` has to be in the same `RUN`. A file that you delete in a later line is still in the earlier layer and takes up space.
- `ENV` creates no layer with files. It doesn't count as one of the three instructions.

### Build the image
```bash
docker build -t optimized-app:latest .
```

### Check your work
```bash
docker image ls optimized-app
docker run -d --rm --name optimized-check optimized-app:latest
sleep 2
docker exec optimized-check wget -qO- http://127.0.0.1:3000; echo
docker exec optimized-check ls /app
docker rm -f optimized-check
```
The application answers, and there is no `tests`, `logs` or `README.md` in the folder. Add a blank line to `src/index.js` and build again: for `npm install`, Docker reports `Using cache`, and the build is done within seconds.

## Question 16: Docker Content Trust

With Docker Content Trust, Docker signs an image when you push it and only pulls images that have a signature. There is no separate command for signing. You switch it on with a variable, and then the usual commands do it.

### Write the commands into the file
```bash
cat > /tmp/exam/q16/dct-commands.sh <<'EOF'
#!/bin/bash
# From here on, docker pull checks signatures and docker push signs
export DOCKER_CONTENT_TRUST=1
docker pull docker.io/library/alpine:latest

# Passphrase of the key that signs this repository
export DOCKER_CONTENT_TRUST_REPOSITORY_PASSPHRASE="my-secure-passphrase"

docker build -t localhost:5000/secure-app:latest /tmp/exam/q16/secure-app
docker push localhost:5000/secure-app:latest
EOF
```
- The `export` lines are important. Without `export`, only the shell knows the variable, and `docker` doesn't.
- The address of the registry is a part of the image name. `docker push` has no option for the target, it reads it from the name.
- The passphrase as a variable is meant for scripts. Without it, Docker asks for it.

Don't run the file. The question says why it can't work on this machine.

### Check your work
```bash
bash -n /tmp/exam/q16/dct-commands.sh && cat /tmp/exam/q16/dct-commands.sh
```
`bash -n` only looks for syntax errors and doesn't run anything.

### Good to know
- `docker trust sign localhost:5000/secure-app:latest` signs and pushes without the variable. The check accepts it too.
- For new projects, people sign with tools like Cosign or Notation.
