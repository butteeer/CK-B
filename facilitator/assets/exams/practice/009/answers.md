# Mixed Practice Questions - Solutions

## Question 1: Repair a website with several faults

Follow the way of a request, from the outside to the inside. Repair one thing, test again, and look if the error is a different one.

### Look at the error
```bash
proxy=$(awk '/www/ {print $1}' /tmp/exam/dns/hosts)
curl -s -H 'Host: www.shop.example' http://$proxy | grep title
ssh proxy sudo tail -2 /var/log/nginx/error.log
```
`502 Bad Gateway` means: the proxy works, but the application behind it refuses the connection. The log shows the address that the proxy uses. It is the one of `old-app`.

### First fault: the name server
```bash
docker inspect -f '{{.Name}} {{.NetworkSettings.Networks.bridge.IPAddress}}' app old-app proxy
app=$(docker inspect -f '{{.NetworkSettings.Networks.bridge.IPAddress}}' app)
sed -i "s/.* app.shop.example/$app app.shop.example/" /tmp/exam/dns/hosts
pkill -HUP dnsmasq
ssh proxy getent hosts app.shop.example
```

### Second fault: the port
```bash
ssh app sudo ss -ltnp
ssh proxy cat /etc/nginx/sites-available/default
ssh proxy "sudo sed -i 's/app.shop.example:8000/app.shop.example:8080/' /etc/nginx/sites-available/default && sudo nginx -t && sudo nginx -s reload"
```
The application listens on `8080`, but the proxy uses `8000`. The reload is also needed for the new address: nginx asks the name server only when it loads its configuration.

### Third fault: the firewall
```bash
proxy=$(awk '/www/ {print $1}' /tmp/exam/dns/hosts)
sleep 1
curl -s -H 'Host: www.shop.example' http://$proxy | grep title
ssh app sudo iptables -L INPUT -n -v --line-numbers
```
Now it is `504 Gateway Time-out`: there is no answer at all. This is typical for a firewall that drops packets. The rule for port `8080` has the comment `only the proxy`, but the address is the one of `old-app`. Replace this rule, and keep all others:
```bash
proxy=$(awk '/www/ {print $1}' /tmp/exam/dns/hosts)
number=$(ssh app sudo iptables -L INPUT -n --line-numbers | awk '/dpt:8080/ {print $1}')
ssh app sudo iptables -R INPUT $number -p tcp -s $proxy --dport 8080 -j ACCEPT
```

### Check your work
```bash
proxy=$(awk '/www/ {print $1}' /tmp/exam/dns/hosts)
app=$(docker inspect -f '{{.NetworkSettings.Networks.bridge.IPAddress}}' app)
curl -s -H 'Host: www.shop.example' http://$proxy
curl -s --max-time 2 http://$app:8080 || echo "refused from here, as it should be"
```

### Good to know
- `502` means refused or a wrong answer, `504` means no answer in time, and `503` means that nobody is there to ask.
- Rules made with `iptables` are gone after a restart. Save them with the package `iptables-persistent`.

## Question 2: Secure SSH on three servers without locking yourself out

### Look at what is used today
```bash
cd /tmp/exam/ssh
ansible servers -b -m shell -a 'ls /etc/ssh/sshd_config.d; sshd -T | grep -E "^(permitroot|password|kbd|maxauth|allowgroups)"'
```
In `sshd`, the **first** value it finds wins. The files in `sshd_config.d` are read at the start, in the order of their names. On `web3`, `05-support.conf` comes before every file with a higher number.

### Write the playbook
```bash
cd /tmp/exam/ssh
cat > ssh.yml <<'EOF'
- name: Secure SSH
  hosts: servers
  become: true
  tasks:
    - name: Create the group
      ansible.builtin.group:
        name: ssh-users

    - name: Add admin to the group, before the rule is used
      ansible.builtin.user:
        name: admin
        groups: ssh-users
        append: true

    - name: Write the rules
      ansible.builtin.copy:
        dest: /etc/ssh/sshd_config.d/00-company.conf
        content: |
          PermitRootLogin no
          PasswordAuthentication no
          KbdInteractiveAuthentication no
          MaxAuthTries 3
          AllowGroups ssh-users
        owner: root
        group: root
        mode: "0600"
        validate: /usr/sbin/sshd -t -f %s
      notify: Reload SSH

    - name: Remove the file of the support
      ansible.builtin.file:
        path: /etc/ssh/sshd_config.d/05-support.conf
        state: absent
      notify: Reload SSH

  handlers:
    - name: Reload SSH
      ansible.builtin.service:
        name: ssh
        state: reloaded
EOF
```
- The order is important: `admin` must be in the group before `AllowGroups` is used
- `append: true` keeps the other groups of `admin`. Without it, `admin` would lose `sudo`
- `validate` tests the file before it is put in place. With a mistake in it, the SSH server would not start any more
- The name `00-company.conf` is read before all others, so it wins

### Try one server first, and keep a second connection open
```bash
cd /tmp/exam/ssh
ansible-playbook ssh.yml --limit web1
ssh web1 whoami
ansible-playbook ssh.yml
ansible-playbook ssh.yml
```
A reload does not close the connections that are open. As long as you have one, you can repair a mistake.

### Check your work
```bash
for server in web1 web2 web3; do ssh $server whoami; ssh -o BatchMode=yes maria@$server whoami || true; done
```

### Good to know
- For many servers, add `serial: 1` and a task that tests a new login, for example `wait_for_connection` after `meta: reset_connection`. Then a mistake only reaches the first server.

## Question 3: Create servers with Terraform, and set them up with Ansible

### The servers
```bash
cd /tmp/exam/cloud
cat >> main.tf <<'EOF'

resource "docker_container" "shop" {
  count = var.servers
  name  = "shop-${count.index + 1}"
  image = "practice-server"
  init  = true

  labels {
    label = "role"
    value = "shop"
  }
}
EOF
tofu init
tofu apply -auto-approve
```
Here, `count` is a good choice: all servers are the same, and the last one is removed first.

### The inventory
```bash
cd /tmp/exam/cloud
cat > shop.docker.yml <<'EOF'
plugin: community.docker.docker_containers
connection_type: docker-cli
filters:
  - include: docker_config.Labels.role | default('') == 'shop'
  - exclude: true
groups:
  shop: true
EOF
echo 'inventory = shop.docker.yml' >> ansible.cfg
ansible-inventory --graph
```
It reads the running containers each time, so it is never out of date.

### The playbook
```bash
cd /tmp/exam/cloud
cat > site.yml <<'EOF'
- name: Set up the shop
  hosts: shop
  gather_facts: false
  tasks:
    - name: Write the page
      ansible.builtin.copy:
        dest: /var/www/html/index.html
        content: "Hello from {{ inventory_hostname }}\n"
        mode: "0644"

    - name: Start nginx
      ansible.builtin.service:
        name: nginx
        state: started
EOF
ansible-playbook site.yml
```

### Check your work
```bash
cd /tmp/exam/cloud
for server in shop-1 shop-2; do curl -s http://$(docker inspect -f '{{.NetworkSettings.Networks.bridge.IPAddress}}' $server); done
tofu apply -auto-approve -var servers=3
ansible-playbook site.yml
tofu apply -auto-approve
```

### Good to know
- The other way is a file that OpenTofu writes: a `local_file` with `content = join("\n", ...)` over all containers. It also works for servers without an inventory plugin.
- Each tool does what it is good at: OpenTofu creates and deletes machines, Ansible changes what is inside. Do not start one from the other with a `provisioner` if you can avoid it.

## Question 4: Clean a server after an attack

All commands run on `server01`.

### Get an overview, without changing anything
```bash
ssh server01 'bash -s' <<'EOF'
cat approved.txt
ps -eo pid,ppid,user,lstart,cmd --forest
awk -F: '$3 == 0' /etc/passwd
cat .ssh/authorized_keys
ls -l /etc/cron.d
sudo ls -l /proc/$(pgrep -x fontcached)/exe
EOF
```
`fontcached` shows `(deleted)`: the attacker has deleted the file, so that nobody finds it. But as long as the program is running, Linux keeps its content, and `/proc/<PID>/exe` still leads to it. This is why the evidence comes first.

### Save the evidence
```bash
ssh server01 'bash -s' <<'EOF'
mkdir -p ~/evidence && cd ~/evidence
sudo cat /proc/$(pgrep -x fontcached)/exe > program
sha256sum program > sha256.txt
cp /etc/cron.d/font-cache cron.txt
grep admin@localhost ~/.ssh/authorized_keys > key.txt
ls -l
EOF
```

### Remove it, in the right order
```bash
ssh server01 'bash -s' <<'EOF'
# 1. What starts it again: the cron job, and the loop
sudo rm /etc/cron.d/font-cache
sudo pkill -f font-cache/refresh
# 2. The program
sudo pkill -x fontcached
# 3. Its files
sudo rm -r /usr/local/lib/font-cache
# 4. The ways back in
sed -i '/admin@localhost/d' ~/.ssh/authorized_keys
sudo sed -i '/^sysbackup:/d' /etc/passwd /etc/shadow
EOF
```
- If you stop `fontcached` first, `refresh` starts it again within a second
- The user `sysbackup` has the user ID 0, so it has all rights of `root`. `userdel` refuses to delete it, because programs with this ID are running. And never use `userdel -r` here: the home folder of this user is `/root`. So remove the lines from both files

### Check your work
```bash
ssh server01 'sleep 2; pgrep -a fontcached; pgrep -af font-cache/refresh; getent passwd sysbackup; ls /etc/cron.d; ps -eo user,cmd | tail -12'
```

### Good to know
- In real life, this is only the first help. You cannot know if you have found everything, so build the server again from a clean image, and replace all passwords and keys that were on it.
- Good places to look at: cron, systemd units and timers, `authorized_keys` of all users, `/etc/passwd`, `/etc/sudoers.d`, `/etc/ld.so.preload`, and programs without a file (`sudo ls -l /proc/*/exe | grep deleted`).

## Question 5: Replace an expired certificate without stopping the website

All commands run on `server01`.

### Look at the problem
```bash
ssh server01 'bash -s' <<'EOF'
curl -sS --cacert ~/new/root.crt https://shop.example
openssl s_client -connect shop.example:443 -showcerts < /dev/null 2> /dev/null | grep -E ' s:| i:'
openssl x509 -in ~/new/shop.crt -noout -subject -issuer -dates -ext subjectAltName
EOF
```
The new certificate was signed by the intermediate authority, and this one by the root.

### Find the right key
```bash
ssh server01 'bash -s' <<'EOF'
cd ~/new
openssl x509 -in shop.crt -noout -pubkey | sha256sum
for key in key-*.pem; do echo "$key $(openssl pkey -in $key -pubout | sha256sum)"; done
EOF
```
Certificate and key belong together if both have the same public key. It is `key-2.pem`.

### Install both, and test before you load them
```bash
ssh server01 'bash -s' <<'EOF'
cd ~/new
sudo cp -a /etc/nginx/tls /etc/nginx/tls.old
cat shop.crt intermediate.crt | sudo tee /etc/nginx/tls/shop.crt > /dev/null
sudo install -o root -g root -m 600 key-2.pem /etc/nginx/tls/shop.key
sudo nginx -t && sudo nginx -s reload
EOF
```
- The own certificate comes first in the file, then the intermediate one. The root is not needed: visitors must already have it
- `nginx -t` also notices a key that does not belong to the certificate
- After a reload, new visitors get the new certificate. Old connections are finished by the old workers, so no download is interrupted

### Check your work
```bash
ssh server01 'bash -s' <<'EOF'
sleep 0.5
curl -sS --cacert ~/new/root.crt https://shop.example
pgrep -a nginx | head -1
EOF
```

### Good to know
- Browsers often have the intermediate certificate from another website, so they show no error if it is missing. `curl` and mobile apps do. Always test with `openssl s_client` too.
- Delete the keys from `/home/admin/new` when everything works, and watch the end date of the new certificate.
