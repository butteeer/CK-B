#!/bin/bash
# Used while the image is built: installs Ansible, and downloads OpenTofu and its providers
set -e

python3 -m venv /opt/ansible
/opt/ansible/bin/pip install --no-cache-dir --quiet "ansible-core==$ANSIBLE_CORE_VERSION" requests
/opt/ansible/bin/ansible-galaxy collection install -p "$(echo /opt/ansible/lib/python3*/site-packages)" "community.docker:==$COMMUNITY_DOCKER_VERSION"
find /opt/ansible -name __pycache__ -prune -exec rm -r {} +

# download REPOSITORY VERSION FILE: a file of a GitHub release, compared with its published checksum
download() {
  local base="https://github.com/$1/releases/download/v$2"
  curl -fsSL --retry 3 -o "$3" "$base/$3"
  curl -fsSL --retry 3 "$base/$4" | grep " $3\$" | sha256sum -c -
}

cd /tmp
file="tofu_${OPENTOFU_VERSION}_linux_${TARGETARCH}.zip"
download opentofu/opentofu "$OPENTOFU_VERSION" "$file" "tofu_${OPENTOFU_VERSION}_SHA256SUMS"
unzip -q "$file" tofu -d /

# provider REPOSITORY NAMESPACE NAME VERSION
provider() {
  local file="terraform-provider-$3_$4_linux_${TARGETARCH}.zip"
  mkdir -p "/providers/registry.opentofu.org/$2/$3"
  cd "/providers/registry.opentofu.org/$2/$3"
  download "$1" "$4" "$file" "terraform-provider-$3_$4_SHA256SUMS"
}
provider opentofu/terraform-provider-local hashicorp local "$PROVIDER_LOCAL_VERSION"
provider opentofu/terraform-provider-random hashicorp random "$PROVIDER_RANDOM_VERSION"
provider kreuzwerker/terraform-provider-docker kreuzwerker docker "$PROVIDER_DOCKER_VERSION"
