# Runs the three virtual machines of CK-B, see vmctl.py
FROM ubuntu:24.04
RUN apt-get update && apt-get install -y --no-install-recommends \
    qemu-system-x86 qemu-utils genisoimage iproute2 iptables dnsmasq-base openssh-client curl ca-certificates python3 && \
    rm -rf /var/lib/apt/lists/*

# The network plugin of the cluster
ARG CALICO_VERSION=v3.33.1
ARG CALICO_SHA256=3368e62807b949438842e31f46c9b6df741731b4c755d0a622dd062b2cb20495
RUN mkdir -p /opt/vm-cluster && \
    curl -fsSL -o /opt/vm-cluster/calico.yaml "https://raw.githubusercontent.com/projectcalico/calico/${CALICO_VERSION}/manifests/calico.yaml" && \
    echo "${CALICO_SHA256}  /opt/vm-cluster/calico.yaml" | sha256sum -c

COPY vmctl.py /opt/vm-cluster/
COPY guest/ /opt/vm-cluster/guest/

EXPOSE 8080
CMD ["python3", "-u", "/opt/vm-cluster/vmctl.py"]
