#!/bin/bash
# Question 7: Make a playbook repeatable

. "$(dirname "$0")/project.sh"
printf '%s\n' '[web]' web1 > hosts
cat > setup.yml <<'EOF'
- name: Set up the shop
  hosts: web
  become: true
  tasks:
    - name: Create the user
      ansible.builtin.shell: useradd -r -d /srv/shop -s /usr/sbin/nologin shop || true

    - name: Create the folder
      ansible.builtin.shell: mkdir -p /srv/shop && chown shop:shop /srv/shop && chmod 750 /srv/shop

    - name: Set the variable for all users
      ansible.builtin.shell: echo 'export SHOP_HOME=/srv/shop' >> /etc/profile.d/shop.sh

    - name: Unpack the theme
      ansible.builtin.shell: tar -xzf /opt/packages/theme.tar.gz -C /srv/shop

    - name: Ask for the version
      ansible.builtin.command: /usr/local/bin/shop-version
      register: version

    - name: Write the information file
      ansible.builtin.copy:
        dest: /srv/shop/info.txt
        content: |
          Shop {{ version.stdout }}
          Set up on {{ now() }}
        mode: "0644"
EOF
servers web1
docker exec -i web1 bash -s <<'EOF'
mkdir -p /opt/packages /tmp/theme/theme
echo 'color: blue' > /tmp/theme/theme/colors.css
tar -C /tmp/theme -czf /opt/packages/theme.tar.gz theme
printf '#!/bin/sh\necho 4.2\n' > /usr/local/bin/shop-version
chmod 755 /usr/local/bin/shop-version
rm -r /tmp/theme
EOF
