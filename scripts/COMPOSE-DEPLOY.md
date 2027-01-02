# CK-B Simulator Deployment Guide

This guide provides instructions for deploying the CK-B Simulator on different operating systems.

## Prerequisites

- Docker Desktop (Windows/Mac) or Docker Engine (Linux)
- 4GB RAM minimum (8GB recommended)
- 10GB free disk space
- Internet connection
- Port 30080 available
- Only for [virtual machines](#virtual-machines): an Intel or AMD processor with virtualization, 4.4GB of free memory and 20GB of free disk space

## Installation

```bash
git clone https://github.com/butteeer/CK-B.git
cd CK-B
docker compose up -d --build
```

The first build takes a while because every image is built on your machine.

## Post-Installation

After successful installation, you can access CK-B Simulator at:
```
http://localhost:30080
```

## Managing CK-B Simulator

### Start Services
```bash
docker compose up -d
```

### Stop Services
```bash
docker compose down
```

Accounts and history are kept. Adding `--volumes` to this command deletes them.

### View Logs
```bash
docker compose logs -f
```

### Update
```bash
git pull
docker compose up -d --build
```

### Accounts

Accounts and history are stored in the `redis-data` volume on this machine. If someone forgets their password, set a new one:
```bash
docker compose exec facilitator node src/manage-account.js reset-password <username>
```

Delete an account and its whole history:
```bash
docker compose exec facilitator node src/manage-account.js delete <username>
```

CK-B uses plain HTTP. Before other people sign up over the internet, put it behind a proxy with HTTPS that passes on `X-Forwarded-Proto` and the original `Host`. With another `Host`, CK-B takes its own pages for a different website and refuses them.

## Virtual Machines

Some practice questions are about the machines of a cluster. They need three virtual machines, and stay locked for everybody who practices with containers. You choose between the two at the top of the Practice page. Everything else works without virtual machines.

- **Linux**: Virtualization must be turned on in the BIOS. `ls /dev/kvm` shows the file when it is
- **Windows**: WSL2 must allow nested virtualization. Nobody has tested this with CK-B yet
- **Mac**: Not possible with an Apple processor

The first start downloads Ubuntu and Kubernetes, and makes the machines. After that, they start from a saved state within seconds. They only run while such a question is open. Two questions, about kube-bench and gVisor, download their tool from its official site when you open them for the first time. To get the disk space back, delete the volume `vm-data`:

```bash
docker compose rm -sf vm-cluster && docker volume rm ck-b_vm-data && docker compose up -d
```

The name of the volume starts with the name of your project folder.

## Troubleshooting

### Common Issues

1. **Port 30080 Already in Use**
   - Check what's using the port: 
     - Windows: `netstat -ano | findstr :30080`
     - Linux/Mac: `lsof -i :30080`
   - Stop the conflicting service or change the port in docker-compose.yml

2. **Docker Not Running**
   - Windows/Mac: Start Docker Desktop
   - Linux: `sudo systemctl start docker`

3. **Permission Issues**
   - Windows: Run PowerShell as Administrator
   - Linux: Add user to docker group or use sudo

4. **Services Not Starting**
   - Check logs: `docker compose logs -f`
   - Ensure sufficient system resources

5. **Pods Stay in `ImagePullBackOff`**
   - Look at the reason: `kubectl describe pod <name>`
   - `429 Too Many Requests` means that Docker Hub's download limit is reached. Without an account, it is 100 downloads per hour for your internet connection
   - Wait up to an hour, then start the exam again. Every full exam begins with a new cluster that downloads its images again, so practicing single questions uses far fewer downloads

6. **Virtual Machines Can't Be Chosen or Don't Start**
   - The Practice page says what is missing
   - Look at the log: `docker compose logs vm-cluster`

### Getting Help

If you encounter issues:
1. Check the logs: `docker compose logs -f`
2. Visit our [GitHub Issues](https://github.com/butteeer/CK-B/issues)
3. Contact support with logs and system information

## Uninstallation

To completely remove CK-B Simulator:

```bash
# Stop and remove containers
docker compose down

# Remove downloaded files
cd ..
rm -rf CK-B
```
