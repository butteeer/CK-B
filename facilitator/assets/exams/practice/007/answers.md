# Ansible Practice Questions - Solutions

All commands run in `/tmp/exam/ansible` on the terminal.

## Question 1: Describe your servers in an inventory

### Write the inventory
```bash
cd /tmp/exam/ansible
cat > hosts <<'EOF'
[web]
web1
web2 http_port=9090

[db]
database ansible_host=db1

[shop:children]
web
db

[web:vars]
http_port=8080
EOF
```
- `ansible_host` is the address, if it differs from the name in the inventory
- `:children` makes a group out of other groups
- A variable of a single host wins over the same variable of its group, so `web2` keeps `9090`

### Check your work
```bash
ansible-inventory --graph --vars
ansible shop -m ping
```

### Good to know
- In larger projects, variables are in the folders `group_vars` and `host_vars` next to the inventory, for example in `group_vars/web.yml`.

## Question 2: Encrypt passwords with Ansible Vault

### Tell Ansible where the vault password is
```bash
cd /tmp/exam/ansible
echo 'vault_password_file = /tmp/exam/vault-password' >> ansible.cfg
```
The project only has the path to the file, not the password.

### Encrypt the file
```bash
cd /tmp/exam/ansible
ansible-vault encrypt group_vars/all/secrets.yml
```
Ansible decrypts it while it runs, so the playbook does not need a change.

### Check your work
```bash
cd /tmp/exam/ansible
head -2 group_vars/all/secrets.yml
ansible-vault view group_vars/all/secrets.yml
ansible-playbook deploy.yml
```

### Good to know
- Change it later with `ansible-vault edit`. The decrypted text is then never in the folder.
- If the passwords were already in Git, encrypting is not enough: they are still in the history. Replace them with new ones.

## Question 3: Manage users with a playbook

### Write the playbook
```bash
cd /tmp/exam/ansible
cat > users.yml <<'EOF'
- name: Manage the users
  hosts: web
  become: true
  tasks:
    - name: Create the group
      ansible.builtin.group:
        name: release

    - name: Create the users
      ansible.builtin.user:
        name: "{{ item.name }}"
        uid: "{{ item.uid }}"
        groups: release
        append: true
        shell: /bin/bash
      loop:
        - { name: kim, uid: 2001 }
        - { name: noor, uid: 2002 }

    - name: Remove the old administrator
      ansible.builtin.user:
        name: oldadmin
        state: absent
        remove: true
EOF
```
- `become: true` uses `sudo` on the server
- `append: true` keeps other groups the user is already in
- `remove: true` also deletes the home folder

### Run it twice
```bash
cd /tmp/exam/ansible
ansible-playbook users.yml
ansible-playbook users.yml
```
The second run ends with `changed=0`. The modules compare the server with your description and only do what is missing.

### Good to know
- `ansible-playbook users.yml --check --diff` shows what would change, without changing it.

## Question 4: Write a settings file from a template

### The template
```bash
cd /tmp/exam/ansible
mkdir -p templates
cat > templates/shop.conf.j2 <<'EOF'
# Written by Ansible. Changes on the server will be lost.
name = {{ inventory_hostname }}
port = {{ http_port }}
workers = {{ workers | default(2) }}
databases = {% for host in groups['db'] %}{{ hostvars[host].db_address }}:5432{{ '' if loop.last else ',' }}{% endfor %}

{% if env == 'test' %}
debug = on
{% endif %}
EOF
```
- `groups['db']` is the list of hosts in the group, and `hostvars[host]` has the variables of another host. They come from the inventory, so the database servers do not have to run
- A line break directly after `%}` is removed. This is why there is an empty line after the loop

### The playbook
```bash
cd /tmp/exam/ansible
cat > site.yml <<'EOF'
- name: Configure the shop
  hosts: web
  become: true
  tasks:
    - name: Create the folder
      ansible.builtin.file:
        path: /etc/shop
        state: directory
        mode: "0755"

    - name: Write the settings
      ansible.builtin.template:
        src: shop.conf.j2
        dest: /etc/shop/shop.conf
        owner: root
        group: www-data
        mode: "0640"
EOF
ansible-playbook site.yml
```

### Check your work
```bash
cd /tmp/exam/ansible
ansible web -b -m command -a 'cat /etc/shop/shop.conf'
ansible-playbook site.yml -e env=test --check --diff
```

### Good to know
- The loop can also be one expression: `groups['db'] | map('extract', hostvars, 'db_address') | map('regex_replace', '$', ':5432') | join(',')`.
- Write permissions with quotes. `0640` without them is a number in YAML.

## Question 5: Reload only after a change

### Use a handler
```bash
cd /tmp/exam/ansible
cat > site.yml <<'EOF'
- name: Configure the web server
  hosts: web
  become: true
  tasks:
    - name: Write the website
      ansible.builtin.template:
        src: site.conf.j2
        dest: /etc/nginx/sites-available/default
        mode: "0644"
      notify: Reload nginx

    - name: Write the cache settings
      ansible.builtin.template:
        src: cache.conf.j2
        dest: /etc/nginx/conf.d/cache.conf
        mode: "0644"
      notify: Reload nginx

    - name: Make sure that nginx runs
      ansible.builtin.service:
        name: nginx
        state: started

  handlers:
    - name: Reload nginx
      ansible.builtin.service:
        name: nginx
        state: reloaded
EOF
```
- A task with `notify` calls the handler only if it has changed something
- Handlers run at the end, and only once, no matter how many tasks have called them
- `reloaded` loads the new configuration while nginx keeps running. `restarted` would stop it

### Check your work
```bash
cd /tmp/exam/ansible
ansible-playbook site.yml
ansible-playbook site.yml
ansible-playbook site.yml -e greeting=Hello
ansible-playbook site.yml
```
The second run has `changed=0` and no handler. The third one runs the handler.

### Good to know
- If a later task fails, the handlers do not run, and the next run sees no change any more. `ansible-playbook --force-handlers` prevents this.

## Question 6: Find out why a variable is wrong

Ansible knows many places for variables. If one is set in several of them, a fixed order decides. From weak to strong, the ones in this project are:

1. `roles/limits/defaults/main.yml`
2. `group_vars/all.yml`
3. `group_vars/<group>.yml`
4. `host_vars/<host>.yml`
5. `roles/limits/vars/main.yml`

### Look at the values from the inventory
```bash
cd /tmp/exam/ansible
ansible-inventory --graph --vars
```
`web1` has `100` and not `500`. The file `group_vars/webserver.yml` belongs to the group `webserver`, but the group is called `web`.

### Repair both causes
```bash
cd /tmp/exam/ansible
mv group_vars/webserver.yml group_vars/web.yml
mkdir -p roles/limits/defaults
mv roles/limits/vars/main.yml roles/limits/defaults/main.yml
```
`vars` of a role is stronger than everything in the inventory. It is for values that nobody should change. A value that others may replace belongs in `defaults`.

### Check your work
```bash
cd /tmp/exam/ansible
ansible-playbook site.yml
grep . /tmp/exam/limits/*
```

### Good to know
- `-e` on the command line is stronger than everything else. It is good for a test, but it hides the real cause.

## Question 7: Make a playbook repeatable

### Use modules that describe the result
```bash
cd /tmp/exam/ansible
cat > setup.yml <<'EOF'
- name: Set up the shop
  hosts: web
  become: true
  tasks:
    - name: Create the user
      ansible.builtin.user:
        name: shop
        system: true
        home: /srv/shop
        create_home: false
        shell: /usr/sbin/nologin

    - name: Create the folder
      ansible.builtin.file:
        path: /srv/shop
        state: directory
        owner: shop
        group: shop
        mode: "0750"

    - name: Set the variable for all users
      ansible.builtin.copy:
        dest: /etc/profile.d/shop.sh
        content: |
          export SHOP_HOME=/srv/shop
        mode: "0644"

    - name: Unpack the theme
      ansible.builtin.unarchive:
        src: /opt/packages/theme.tar.gz
        dest: /srv/shop
        remote_src: true
        creates: /srv/shop/theme

    - name: Ask for the version
      ansible.builtin.command: /usr/local/bin/shop-version
      register: version
      changed_when: false

    - name: Write the information file
      ansible.builtin.copy:
        dest: /srv/shop/info.txt
        content: |
          Shop {{ version.stdout }}
        mode: "0644"
EOF
```
- `copy` writes the whole file, so the repeated lines of the old playbook disappear. `lineinfile` would leave them there
- `creates` skips the task if the folder already exists
- `command` cannot know if it has changed something, so it always says yes. `changed_when: false` tells Ansible that this one only reads
- The date was different in each run, so the file changed each time

### Check your work
```bash
cd /tmp/exam/ansible
ansible-playbook setup.yml
ansible-playbook setup.yml
ansible web -b -m shell -a 'cat /etc/profile.d/shop.sh /srv/shop/info.txt; ls -ld /srv/shop'
```

### Good to know
- With `creates`, a newer package is not unpacked. If packages change, put the version into the name of the folder.

## Question 8: Loop over a list of people

### Write the playbook
```bash
cd /tmp/exam/ansible
cat > team.yml <<'EOF'
- name: Manage the people
  hosts: web
  become: true
  vars_files:
    - people.yml
  vars:
    active_people: "{{ people | selectattr('active') | list }}"
    former_people: "{{ people | rejectattr('active') | list }}"
  tasks:
    - name: Create the groups
      ansible.builtin.group:
        name: "{{ item }}"
      loop: "{{ active_people | map(attribute='groups') | flatten | unique }}"

    - name: Create the active people
      ansible.builtin.user:
        name: "{{ item.name }}"
        groups: "{{ item.groups }}"
        append: false
        shell: "{{ item.shell | default('/bin/bash') }}"
      loop: "{{ active_people }}"
      loop_control:
        label: "{{ item.name }}"

    - name: Remove the others
      ansible.builtin.user:
        name: "{{ item.name }}"
        state: absent
        remove: true
      loop: "{{ former_people }}"
      loop_control:
        label: "{{ item.name }}"
EOF
ansible-playbook team.yml
```
- `selectattr('active')` keeps the entries where `active` is true, and `rejectattr` the others
- `map(attribute='groups') | flatten | unique` makes one list of all groups, each only once
- `append: false` removes the user from all groups that are not in the list. So `jonas` leaves `finance`

### Check your work
```bash
cd /tmp/exam/ansible
ansible-playbook team.yml
ansible web -b -m shell -a 'id amira; id jonas; id mia; id lena || true'
```

### Good to know
- `label` keeps the output short. Without it, Ansible prints the whole entry for each step, which could contain passwords.

## Question 9: Turn a playbook into a role

### Create the folders and move the files
```bash
cd /tmp/exam/ansible
mkdir -p roles/website/{tasks,handlers,templates,defaults,meta}
mv templates/site.conf.j2 roles/website/templates/
```
Ansible knows these names and loads the file `main.yml` in each of them. A role finds its own templates without a path.

### Describe the inputs
```bash
cd /tmp/exam/ansible
cat > roles/website/defaults/main.yml <<'EOF'
website_port: 8080
website_env: prod
EOF
cat > roles/website/meta/argument_specs.yml <<'EOF'
argument_specs:
  main:
    short_description: Sets up a website with nginx
    options:
      website_name:
        type: str
        required: true
        description: Name that the website shows
      website_port:
        type: int
        default: 8080
        description: Port of the website, from 1024 to 65535
      website_env:
        type: str
        default: prod
        choices: [dev, prod]
        description: Environment of the website
EOF
```
Ansible checks the inputs against `argument_specs.yml` before the first task of the role. It knows types and choices, but no ranges. The port needs a task of its own.

### Write the tasks and the handler
```bash
cd /tmp/exam/ansible
cat > roles/website/tasks/main.yml <<'EOF'
- name: Check the port
  ansible.builtin.assert:
    that: website_port | int >= 1024 and website_port | int <= 65535
    fail_msg: website_port must be from 1024 to 65535, but it is {{ website_port }}
    quiet: true

- name: Write the configuration
  ansible.builtin.template:
    src: site.conf.j2
    dest: /etc/nginx/sites-available/default
    mode: "0644"
  notify: Reload nginx

- name: Start nginx
  ansible.builtin.service:
    name: nginx
    state: started
EOF
cat > roles/website/handlers/main.yml <<'EOF'
- name: Reload nginx
  ansible.builtin.service:
    name: nginx
    state: reloaded
EOF
```

### Use the role
```bash
cd /tmp/exam/ansible
cat > site.yml <<'EOF'
- name: Set up the website
  hosts: web
  become: true
  roles:
    - role: website
      vars:
        website_name: Flower shop
        website_port: 8080
        website_env: prod
EOF
ansible-playbook site.yml
```

### Check your work
```bash
cd /tmp/exam/ansible
ansible web -m command -a 'curl -s http://localhost:8080'
ansible-playbook site.yml -e website_port=80 | grep website_port
```

### Good to know
- `ansible-doc -t role -r roles website` shows the description of the inputs as help.
- The names of all variables start with the name of the role. So two roles never use the same variable by accident.

## Question 10: Go back after a failed update

### Write the playbook
```bash
cd /tmp/exam/ansible
cat > deploy.yml <<'EOF'
- name: Install a version of the shop
  hosts: web
  become: true
  tasks:
    - name: Look for the new version
      ansible.builtin.stat:
        path: /srv/shop/releases/{{ version }}
      register: new

    - name: Stop if it does not exist
      ansible.builtin.assert:
        that: new.stat.exists
        fail_msg: The version {{ version }} does not exist

    - name: Remember the version that is used now
      ansible.builtin.stat:
        path: /srv/shop/current
      register: before

    - name: Install it, or go back
      block:
        - name: Use the new version
          ansible.builtin.file:
            src: /srv/shop/releases/{{ version }}
            dest: /srv/shop/current
            state: link

        - name: Ask the shop if it works
          ansible.builtin.uri:
            url: http://localhost/health

      rescue:
        - name: Use the version from before
          ansible.builtin.file:
            src: "{{ before.stat.lnk_source }}"
            dest: /srv/shop/current
            state: link

        - name: Report the failure
          ansible.builtin.fail:
            msg: Version {{ version }} does not work. {{ before.stat.lnk_source | basename }} is used again.
EOF
```
- `stat` reads where the link leads **before** it is changed. Afterwards, it would be too late
- If a task in `block` fails, Ansible continues with `rescue`
- After a `rescue` that succeeds, the run counts as successful. This is why the last task fails on purpose

### Check your work
```bash
cd /tmp/exam/ansible
ansible-playbook deploy.yml -e version=2.1
ansible-playbook deploy.yml -e version=2.0 || echo "failed, as expected"
ansible web -m command -a 'curl -s http://localhost/'
```
The shop still shows `Shop 2.1`.

### Good to know
- A block can also have `always`. These tasks run in both cases, for example to remove temporary files.

## Question 11: Update servers one after the other

### Write the playbook
```bash
cd /tmp/exam/ansible
cat > update.yml <<'EOF'
- name: Update the shop
  hosts: web
  become: true
  gather_facts: false
  serial: 1
  tasks:
    - name: Install the new version
      ansible.builtin.command: shop-update {{ version }}

    - name: Wait until the shop shows the new version
      ansible.builtin.uri:
        url: http://localhost/version
        return_content: true
      register: shop
      until: shop.status == 200 and shop.content | trim == version | string
      retries: 5
      delay: 1
EOF
```
- `serial: 1` runs the whole play for one server, then for the next one. Without it, Ansible runs each task on all servers at the same time
- `until` repeats the task until the condition is true. Here it tries for about 5 seconds and then fails
- If all servers of a round have failed, Ansible stops. With `serial: 1`, one failure is enough

`serial` alone does not help: `shop-update` is done long before the shop is ready.

### Check your work
```bash
cd /tmp/exam/ansible
ansible-playbook update.yml -e version=2.0
ansible web2 -b -m file -a 'path=/etc/shop-broken state=touch'
ansible-playbook update.yml -e version=2.1 || echo "failed, as expected"
ansible web -m command -a 'cat /var/www/html/version' || true
```
`web1` has `2.1`, `web2` is broken, and `web3` still has `2.0`. Repair `web2`:
```bash
cd /tmp/exam/ansible
ansible web2 -b -m file -a 'path=/etc/shop-broken state=absent'
ansible-playbook update.yml -e version=2.1
```

### Good to know
- With more servers, start small: `serial: [1, 5, "25%"]` updates one server, then five, and then a quarter of them at a time. Then also set `max_fail_percentage: 0`, so that one failure in a larger round stops everything.

## Question 12: Build an inventory from running containers

### Look at the labels
```bash
docker ps --format '{{.Names}}: {{.Labels}}'
```

### Write the inventory
```bash
cd /tmp/exam/ansible
cat > containers.docker.yml <<'EOF'
plugin: community.docker.docker_containers
connection_type: docker-cli
filters:
  - include: docker_config.Labels.managed | default('') == 'yes'
  - exclude: true
keyed_groups:
  - key: docker_config.Labels.role | default('')
    prefix: ''
    separator: ''
  - key: docker_config.Labels.env | default('')
    prefix: env
EOF
```
- `docker-cli` runs the commands with `docker exec`, so no SSH server is needed
- The filters are read from top to bottom, and the first one that fits decides. Everything that is not included by the first one is left out by the second
- `keyed_groups` makes a group for each value it finds. By default, there is a `_` between the prefix and the value, and also in front of a value without a prefix. `separator: ''` removes it

### Check your work
```bash
cd /tmp/exam/ansible
ansible-inventory --graph
ansible env_prod -m ping
```

### Good to know
- The name of the file is important: the plugin only accepts names that end with `docker.yml` or `docker.yaml`.
- All cloud providers have such plugins. They work in the same way, with tags instead of labels.
