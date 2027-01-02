# A small server with normal users, for questions about Linux. It is packed into the
# jumphost as a file, because the cleanup of a session deletes all Docker images.
FROM ubuntu:22.04 AS server-tools
RUN apt-get update && apt-get install -y --no-install-recommends gcc libc6-dev
COPY server/*.c /src/
WORKDIR /out
RUN gcc -O1 -s -o stock-sync /src/stock-sync.c && \
    gcc -O1 -s -o status-page /src/status-page.c && \
    gcc -shared -fPIC -DVERSION=1 -Wl,-soname,libledger.so.1 -o libledger.so.1.4 /src/libledger.c && \
    gcc -shared -fPIC -DVERSION=2 -Wl,-soname,libledger.so.2 -o libledger.so.2.1 /src/libledger.c && \
    gcc -O1 -s -o ledger /src/ledger.c ./libledger.so.2.1

FROM ubuntu:22.04 AS server
RUN apt-get update && apt-get install -y --no-install-recommends \
    acl auditd cron curl iproute2 iptables iputils-ping less libcap2-bin logrotate lsof nano \
    netcat-openbsd nftables nginx-light openssh-server openssl procps python3 rsync strace sudo vim-tiny && \
    rm -rf /var/lib/apt/lists/* /etc/ssh/ssh_host_* /var/log/apt /var/log/dpkg.log
RUN useradd -m -s /bin/bash -G sudo,adm admin && \
    echo 'admin ALL=(ALL) NOPASSWD: ALL' > /etc/sudoers.d/admin && chmod 440 /etc/sudoers.d/admin && \
    ln -s vim.tiny /usr/bin/vim
COPY --from=server-tools /out/ /usr/local/share/practice/
COPY server/start-server.sh /usr/local/sbin/start-server
RUN chmod 755 /usr/local/sbin/start-server

FROM ubuntu:22.04 AS server-archive
COPY --from=server / /server
RUN tar -C /server --numeric-owner -czf /practice-server.tar.gz .

# Ansible, and OpenTofu (the open-source version of Terraform) with its providers.
# The providers are stored in the image, so "tofu init" works without the internet.
FROM ubuntu:22.04 AS automation-tools
ARG TARGETARCH
ARG ANSIBLE_CORE_VERSION=2.17.14
ARG COMMUNITY_DOCKER_VERSION=5.4.2
ARG OPENTOFU_VERSION=1.13.14
ARG PROVIDER_LOCAL_VERSION=2.9.1
ARG PROVIDER_RANDOM_VERSION=3.9.1
ARG PROVIDER_DOCKER_VERSION=4.7.0
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl python3-venv unzip
COPY automation/download.sh /download.sh
RUN bash /download.sh

# Base Image
FROM ubuntu:22.04

# Switch to root user for installations
USER 0

# Update and install required dependencies
RUN apt-get update && apt-get install -y \
    curl \
    wget \
    apt-transport-https \
    ca-certificates \
    gnupg \
    lsb-release \
    software-properties-common \
    openssh-server \
    vim \
    bash-completion\
    nano \
    docker.io\
    jq \
    bc

# Accept build-time architecture argument
ARG TARGETARCH

#install kubectl for x86_64 and ARM64 architectures
RUN if [ "$TARGETARCH" = "amd64" ]; then \
    curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl" \
    && chmod +x kubectl \
    && mv kubectl /usr/local/bin/kubectl; \
    elif [ "$TARGETARCH" = "arm64" ]; then \
    curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/arm64/kubectl" \
    && chmod +x kubectl \
    && mv kubectl /usr/local/bin/kubectl; \
    fi

# Install Helm
RUN curl -fsSL -o get_helm.sh https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 \
    && chmod 700 get_helm.sh \
    && ./get_helm.sh \
    && rm get_helm.sh

#override docker daemon to use cfg2group
RUN echo '{ "exec-opts": ["native.cgroupdriver=cgroupfs"] }' > /etc/docker/daemon.json

# Docker cannot start containers when its data is on the overlay filesystem of this container
VOLUME /var/lib/docker

# Set up SSH server
RUN mkdir -p /var/run/sshd

# Generate SSH host keys
RUN ssh-keygen -A

# Disable SSH authentication (VERY INSECURE: USE WITH CAUTION)
RUN sed -i 's/#PermitRootLogin prohibit-password/PermitRootLogin yes/' /etc/ssh/sshd_config
RUN sed -i 's/#PasswordAuthentication yes/PasswordAuthentication yes/' /etc/ssh/sshd_config
RUN sed -i 's/#PermitEmptyPasswords no/PermitEmptyPasswords yes/' /etc/ssh/sshd_config
RUN sed -i 's/#PubkeyAuthentication yes/PubkeyAuthentication no/' /etc/ssh/sshd_config
RUN sed -i 's/#UsePAM yes/UsePAM no/' /etc/ssh/sshd_config

# Completely remove password requirement
RUN echo "root::0:0:root:/root:/bin/bash" > /etc/passwd

# Create a new user 'candidate' with Docker permissions
RUN useradd -m candidate

#disable password login for candidate user
RUN echo "candidate::0:0:candidate:/home/candidate:/bin/bash" > /etc/passwd
RUN echo "candidate:x:1000:1000:candidate:/home/candidate:/bin/bash" >> /etc/passwd

# Set up Minikube cluster on startup
RUN mkdir -p /home/candidate/.kube /home/candidate/.minikube
RUN chown -R candidate: /home/candidate/.kube /home/candidate/.minikube

# Tools for questions about Linux and networking
RUN apt-get update && apt-get install -y --no-install-recommends \
    dnsutils iputils-ping nftables sshpass tcpdump traceroute && \
    rm -rf /var/lib/apt/lists/*
COPY --from=server-archive /practice-server.tar.gz /usr/local/share/practice-server.tar.gz
COPY --from=automation-tools /opt/ansible /opt/ansible
COPY --from=automation-tools /tofu /usr/local/bin/tofu
COPY --from=automation-tools /providers /usr/local/share/tofu-providers
COPY automation/tofurc /home/candidate/.tofurc
# Commands written for Terraform work too
RUN ln -s tofu /usr/local/bin/terraform && ln -s /opt/ansible/bin/ansible* /usr/local/bin/

# Copy exam environment scripts
COPY scripts/prepare-exam-env.sh /usr/local/bin/prepare-exam-env
COPY scripts/prepare-question-env.sh /usr/local/bin/prepare-question-env
COPY scripts/cleanup-exam-env.sh /usr/local/bin/cleanup-exam-env
COPY scripts/reset-machine.sh /usr/local/bin/reset-machine
COPY scripts/practice-machines.sh /usr/local/bin/practice-machines
COPY scripts/virtual-machines.sh /usr/local/bin/virtual-machines
COPY scripts/start.sh /usr/local/bin/start-jumphost

# Make scripts executable
RUN chmod +x /usr/local/bin/prepare-exam-env
RUN chmod +x /usr/local/bin/prepare-question-env
RUN chmod +x /usr/local/bin/cleanup-exam-env
RUN chmod +x /usr/local/bin/reset-machine
RUN chmod +x /usr/local/bin/practice-machines
RUN chmod +x /usr/local/bin/virtual-machines
RUN chmod +x /usr/local/bin/start-jumphost

RUN mkdir -p /tmp/exam-env

# Expose SSH port
EXPOSE 22

RUN echo "export TERM=xterm" >> /home/candidate/.bashrc
RUN echo "export KUBECONFIG=/home/candidate/.kube/kubeconfig" >> /home/candidate/.bashrc
RUN echo "PS1='\[\e[32m\]\u@\h:\w\$ \[\e[0m\]'" >> /home/candidate/.bashrc

#set kubectl autocompletion
RUN echo "source /usr/share/bash-completion/bash_completion" >> /home/candidate/.bashrc && \
    echo "source <(kubectl completion bash)" >> /home/candidate/.bashrc && \
    echo "alias k=kubectl" >> /home/candidate/.bashrc && \
    echo "complete -F __start_kubectl k" >> /home/candidate/.bashrc && \
    echo "source <(helm completion bash)" >> /home/candidate/.bashrc

#start ssh service
RUN useradd -r -s /usr/sbin/nologin sshd
# RUN service ssh start

# Keep a clean copy of what users can change, for reset-machine
RUN mkdir -p /usr/local/share/clean-machine && cd /usr/local/share/clean-machine && \
    cp -a /home/candidate home && rm -rf home/.kube && \
    cp -a /root root && \
    cp -a /etc/docker/daemon.json . && \
    ls /usr/local/bin > tools

ENV CLUSTER_NAME=cluster

# Start SSH and Docker on container start
CMD ["/usr/local/bin/start-jumphost"]
