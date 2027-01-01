# Security Practice Questions - Solutions

Commands for `server01` are run there, after `ssh server01`.

## Question 1: Turn off root and password login

### See which settings are used
```bash
ssh server01 'sudo sshd -T | grep -iE "permitrootlogin|passwordauth|kbdinteractive"; grep -rn . /etc/ssh/sshd_config.d/'
```
`sshd -T` shows the settings that are really used. For most settings, the **first** value that SSH finds is used, and the files in `sshd_config.d` are read before the rest of `sshd_config`. So a change at the end of `sshd_config` has no effect here.

### Change them
```bash
ssh server01 'sudo tee /etc/ssh/sshd_config.d/10-installer.conf' <<'EOF'
PermitRootLogin no
PasswordAuthentication no
KbdInteractiveAuthentication no
EOF
```
`KbdInteractiveAuthentication` is easily forgotten. With it, the server asks for the password as a "question", and passwords still work.

### Test and load them
```bash
ssh server01 'sudo sshd -t && sudo kill -HUP $(cat /run/sshd.pid)'
```
`sshd -t` finds mistakes before they lock you out.

### Check your work
```bash
ssh server01 'sudo sshd -T | grep -iE "permitrootlogin|passwordauth|kbdinteractive"'
ssh root@server01 true || echo refused
```

### Good to know
- On a real server, keep your connection open and test the login in a second window before you close it.

## Question 2: Find files that everybody can change

### Write the list
```bash
ssh server01 'find /srv/shop -type f -perm -o=w | tee /home/admin/writable.txt'
```
`-type f` leaves out folders and links. A link always shows `rwxrwxrwx`, but that means nothing: the permissions of its target count. `-perm -o=w` finds files where others (`o`) may write (`w`), whatever the other permissions are.

### Take the permission away
```bash
ssh server01 'sudo find /srv/shop -type f -perm -o=w -exec chmod o-w {} +'
```
`o-w` removes only this one permission. A fixed number like `644` would also change the others, and `backup.sh` could not be started any more. With `-exec ... +`, names with spaces are no problem.

### Check your work
```bash
ssh server01 'find /srv/shop -type f -perm -o=w; ls -l /srv/shop/bin'
```

### Good to know
- `/srv/shop/uploads` has the permissions `1777`, like `/tmp`. Everybody can create files there, but because of the `1` (sticky bit), only the owner can delete them.

## Question 3: Find the password that was guessed

### Who has many failed attempts?
```bash
ssh server01 "sudo grep 'Failed password' /var/log/auth.log | grep -oP 'from \K\S+' | sort | uniq -c | sort -rn"
```
Two addresses have far more than three. `\K` makes `grep -o` print only what comes after it.

### Which of them got in?
```bash
ssh server01 "sudo grep 'Accepted password' /var/log/auth.log | grep -E '203.0.113.77|198.51.100.23'"
```
The address with the most attempts never got in. `198.51.100.23` did, first at `07:15:30`, as `backup`.

### Count the attempts and write down the values
```bash
ssh server01 'bash -s' <<'EOF'
address=198.51.100.23
first=$(sudo grep "Accepted password.*from $address " /var/log/auth.log | head -1)
{
  echo "address=$address"
  echo "user=$(awk '{print $9}' <<< "$first")"
  echo "time=$(awk '{print $3}' <<< "$first")"
  echo "failed=$(sudo sed '/Accepted password.*from 198.51.100.23 /q' /var/log/auth.log | grep -c "Failed password.*from $address ")"
} > /home/admin/attack.txt
EOF
```
`sed '/.../q'` stops at the first successful login, so only the attempts before it are counted.

### Check your work
```bash
ssh server01 cat /home/admin/attack.txt
```

### Good to know
- The next steps in real life: lock the account, close the open connections, and find out what the attacker did after `07:15:30`.

## Question 4: Lock an account after wrong passwords

### Set the limits
```bash
ssh server01 'sudo tee /etc/security/faillock.conf' <<'EOF'
deny = 5
fail_interval = 900
unlock_time = 600
EOF
```
The times are in seconds.

### Use it for every login
All services with passwords include the file `/etc/pam.d/common-auth`. The order of the lines is important:
```bash
ssh server01 'sudo tee /etc/pam.d/common-auth' <<'EOF'
auth    required                        pam_faillock.so preauth
auth    [success=1 default=ignore]      pam_unix.so nullok
auth    [default=die]                   pam_faillock.so authfail
auth    sufficient                      pam_faillock.so authsucc
auth    requisite                       pam_deny.so
EOF
```
1. `preauth` refuses the login if the account is locked
2. `pam_unix` tests the password. If it is right, `success=1` jumps over the next line
3. `authfail` counts a wrong password and ends the login
4. `authsucc` sets the count back to zero. Because of `sufficient`, the login ends here with success

A new login reads the files again, so nothing has to be restarted.

### Check your work
```bash
ssh server01 'sudo faillock --user mia; grep faillock /etc/pam.d/common-auth'
for try in 1 2 3 4 5; do sshpass -p wrong ssh -o PubkeyAuthentication=no -o NumberOfPasswordPrompts=1 mia@server01 true; done
sshpass -p Correct-Horse-7 ssh -o PubkeyAuthentication=no -o NumberOfPasswordPrompts=1 mia@server01 echo open || echo locked
ssh server01 'sudo faillock --user mia; sudo faillock --user mia --reset'
```

### Good to know
- `root` is not locked by default, so nobody can lock you out completely. `even_deny_root` changes this.
- The lock can also be misused: who knows a name can lock this account. This is why the lock ends by itself.

## Question 5: Replace dangerous sudo rules

### Why are the rules dangerous?
- `vim` can start a shell with `:!sh`. It runs as `root`, because `vim` does
- `less` can do the same with `!sh`. The `*` also allows paths like `/var/log/shop/../../../etc/shadow`
- `nginx` without fixed options accepts any configuration with `-c`, and can then show every file

### Write exact rules
```bash
ssh server01 'sudo tee /etc/sudoers.d/lena' <<'EOF'
lena ALL=(root) NOPASSWD: sudoedit /etc/shop/shop.conf
lena ALL=(root) NOPASSWD: /usr/sbin/nginx -t, /usr/sbin/nginx -s reload
EOF
ssh server01 'sudo visudo -c'
```
`sudoedit` makes a copy of the file, starts the editor as `lena`, and only then writes the result back as `root`. If a rule names options, only these options are allowed. `visudo -c` tests the files: a mistake could turn off `sudo` completely.

### Give access to the logs
```bash
ssh server01 'sudo setfacl -R -m u:lena:rX /var/log/shop && sudo setfacl -d -m u:lena:rX /var/log/shop'
```
Reading does not need `sudo`. The second command is the default for files that are created later.

### Check your work
```bash
ssh server01 'sudo -l -U lena; sudo -u lena cat /var/log/shop/orders.log; sudo -u lena sudo -n less /etc/shadow || true'
```

### Good to know
- [GTFOBins](https://gtfobins.github.io/) lists programs that can start a shell or change files. Look there before you allow a program with `sudo`.

## Question 6: Create a certificate authority for a website

### The authority
```bash
cd /tmp/exam/ca
openssl req -x509 -newkey rsa:3072 -nodes -days 365 -subj "/CN=Shop CA" -keyout ca.key -out ca.crt
chmod 600 ca.key
```
`-x509` creates a certificate that signs itself. With the default settings, it gets `CA:TRUE`, which means that it can sign others.

### The certificate of the website
```bash
cd /tmp/exam/ca
openssl req -newkey rsa:2048 -nodes -subj "/CN=shop.example" -keyout shop.key -out shop.csr
cat > shop.ext <<'EOF'
basicConstraints = CA:FALSE
extendedKeyUsage = serverAuth
subjectAltName = DNS:shop.example, DNS:www.shop.example
EOF
openssl x509 -req -in shop.csr -CA ca.crt -CAkey ca.key -CAcreateserial -days 90 -extfile shop.ext -out shop.crt
```
Browsers only look at the names in `subjectAltName`. The CN alone is not enough.

### Install it
```bash
cd /tmp/exam/ca
ssh server01 'sudo tee /etc/nginx/tls/shop.crt > /dev/null' < shop.crt
ssh server01 'sudo tee /etc/nginx/tls/shop.key > /dev/null' < shop.key
ssh server01 'sudo nginx -t && sudo nginx -s reload'
```

### Check your work
```bash
sleep 1
address=$(ssh server01 hostname -i)
for name in shop.example www.shop.example; do curl -s --cacert /tmp/exam/ca/ca.crt --resolve $name:443:$address https://$name; done
```

### Good to know
- Look at a certificate with `openssl x509 -in shop.crt -noout -text`.
- Who has `ca.key` can create a trusted certificate for any name. This is why it never belongs on a web server.

## Question 7: Find programs with special rights

### Find all of them
```bash
ssh server01 'bash -s' <<'EOF'
{
  sudo find / -xdev -type f -perm /6000
  sudo getcap -r / 2> /dev/null | sed 's/ cap_[^ ]*$//'
} | sort -u > /tmp/found.txt
grep -vxFf /etc/approved-programs /tmp/found.txt | tee /home/admin/suspicious.txt
EOF
```
- `-perm /6000` finds files with setuid (4000) **or** setgid (2000). With `-6000`, both would be necessary
- `-xdev` stays on the disk of the server and leaves out `/proc`
- Capabilities are not part of the permissions, so `find` and `ls` do not show them. `getcap` does
- `grep -vxFf` prints the lines that are not in the other file

### Take the rights away
```bash
ssh server01 'bash -s' <<'EOF'
while read -r program; do
  sudo chmod u-s,g-s "$program"
  sudo setcap -r "$program" 2> /dev/null
done < /home/admin/suspicious.txt
EOF
```
`setcap -r` prints an error for programs without capabilities, which is fine here.

### Check your work
```bash
ssh server01 'cat /home/admin/suspicious.txt; ls -l /usr/local/bin/search-files; sudo getcap -r /usr/local /opt /srv'
```

### Good to know
- A `find` with setuid is enough to become `root`: `find . -exec sh -p \;`. The same is true for a Python with `cap_setuid`.

## Question 8: Protect a website with HTTP headers

### Put the headers into a file
```bash
ssh server01 'sudo tee /etc/nginx/snippets/security-headers.conf' <<'EOF'
add_header Strict-Transport-Security "max-age=31536000" always;
add_header X-Content-Type-Options "nosniff" always;
add_header X-Frame-Options "DENY" always;
add_header Content-Security-Policy "default-src 'self'" always;
EOF
```
Without `always`, nginx leaves the headers out on error pages.

### Use it
```bash
ssh server01 'sudo bash -s' <<'EOF'
site=/etc/nginx/sites-available/default
sed -i 's|^    root /var/www/shop;|&\n    server_tokens off;\n    include snippets/security-headers.conf;|' $site
sed -i 's|^        add_header Cache-Control.*|&\n        include snippets/security-headers.conf;|' $site
nginx -t && nginx -s reload
EOF
```
The second `include` is the important one. As soon as a `location` has its own `add_header`, nginx ignores **all** headers from the level above. So `/api/` needs the file again.

### Check your work
```bash
sleep 1
ssh server01 'for path in / /api/ /missing; do echo "== $path"; curl -skI https://localhost$path; done'
```

### Good to know
- Try `Strict-Transport-Security` with a short time first. Browsers remember it, so you cannot go back to HTTP for a year.

## Question 9: Let only known devices in

### The certificate for anna
```bash
cd /tmp/exam/pki
openssl req -newkey rsa:2048 -nodes -subj "/CN=anna" -keyout anna.key -out anna.csr
printf '%s\n' 'basicConstraints = CA:FALSE' 'extendedKeyUsage = clientAuth' > client.ext
openssl x509 -req -in anna.csr -CA ca.crt -CAkey ca.key -CAcreateserial -days 90 -extfile client.ext -out anna.crt
```
`extendedKeyUsage = clientAuth` limits it to clients.

### Copy the authority and the list of revoked certificates
```bash
cd /tmp/exam/pki
ssh server01 'sudo tee /etc/nginx/tls/devices.crt > /dev/null' < ca.crt
ssh server01 'sudo tee /etc/nginx/tls/revoked.pem > /dev/null' < revoked.pem
```
The server only needs the certificate `ca.crt`. The key stays here.

### Ask for the certificate
```bash
ssh server01 'sudo tee /etc/nginx/sites-available/default > /dev/null' <<'EOF'
server {
    listen 443 ssl;
    server_name shop.example;
    ssl_certificate     /etc/nginx/tls/shop.crt;
    ssl_certificate_key /etc/nginx/tls/shop.key;

    ssl_client_certificate /etc/nginx/tls/devices.crt;
    ssl_crl                /etc/nginx/tls/revoked.pem;
    ssl_verify_client      optional;

    location / { return 200 "public page\n"; }

    location /admin/ {
        if ($ssl_client_verify != SUCCESS) { return 403; }
        return 200 "administration\n";
    }
}
EOF
ssh server01 'sudo nginx -t && sudo nginx -s reload'
```
The connection is encrypted before the server knows the path. So the certificate can only be demanded for the whole website: with `on`, `/` would be closed too. `optional` asks for it, and `/admin/` looks at the result.

### Check your work
```bash
sleep 1
cd /tmp/exam/pki; address=$(ssh server01 hostname -i)
curl -sk https://$address/
curl -sk --cert anna.crt --key anna.key https://$address/admin/
curl -sk -o /dev/null -w '%{http_code}\n' https://$address/admin/
curl -sk -o /dev/null -w '%{http_code}\n' --cert boris.crt --key boris.key https://$address/admin/
```
The last two are `403` and `400`.

### Good to know
- A list of revoked certificates has an end date. If you do not replace it in time, nginx refuses **all** certificates.

## Question 10: An account only for file transfer

### Prepare the folder
```bash
ssh server01 'bash -s' <<'EOF'
sudo chown root:root /srv/exchange /srv/exchange/partner
sudo chmod 755 /srv/exchange /srv/exchange/partner
sudo chown partner:partner /srv/exchange/partner/upload
EOF
```
SSH only accepts a folder as the new `/` if it belongs to `root` and nobody else can change it. Otherwise, every login fails. This is why `partner` gets the subfolder `upload`.

### Limit the account
```bash
ssh server01 'sudo tee /etc/ssh/sshd_config.d/20-partner.conf' <<'EOF'
Match User partner
    ChrootDirectory /srv/exchange/partner
    ForceCommand internal-sftp
    DisableForwarding yes
    PermitTTY no
Match all
EOF
ssh server01 'sudo sshd -t && sudo kill -HUP $(cat /run/sshd.pid)'
```
- `internal-sftp` is part of the SSH server. The normal `sftp-server` would be missing in the new `/`
- `ForceCommand` does not stop tunnels. Without `DisableForwarding`, `partner` could still reach all internal services
- `Match all` ends the block. Without it, the settings that are read after this file would only apply to `partner`

### Check your work
```bash
echo 'ls -l /' | sftp -q -i /tmp/exam/partner/key -b - partner@server01
ssh -i /tmp/exam/partner/key partner@server01 id || echo refused
ssh server01 whoami
```

### Good to know
- If a login fails, the SSH server knows the reason: `bad ownership or modes for chroot directory`. Look in its log, or start a second one with `sudo /usr/sbin/sshd -d -p 2222`.

## Question 11: Use port 443 without root

### Set owner and permissions first
```bash
ssh server01 'sudo chown root:status /usr/local/bin/status-page && sudo chmod 750 /usr/local/bin/status-page'
```
`status` can start the program through its group, but not change it. All others get nothing.

### Then give it the right
```bash
ssh server01 'sudo setcap cap_net_bind_service=ep /usr/local/bin/status-page'
```
The order is important: `chown` removes the capabilities of a file. `cap_net_bind_service` only allows low ports. With setuid, the program would have all rights of `root`.

### Start it
```bash
ssh server01 'sudo -u status setsid status-page > /dev/null 2>&1 < /dev/null &'
```

### Check your work
```bash
sleep 1
ssh server01 'getcap /usr/local/bin/status-page; ls -l /usr/local/bin/status-page; ps -o user,args -C status-page; curl -s http://localhost:443'
```

### Good to know
- This only works for compiled programs. For a script, the right would have to go to `python3` or `bash`, and then every script would have it. With systemd, use `AmbientCapabilities=CAP_NET_BIND_SERVICE` in the service instead.

## Question 12: Find out who changed a file

### Who opened the file?
```bash
ssh server01 'sudo ausearch -if /var/log/audit/audit.log -f /etc/shop/payout.conf -i' | grep SYSCALL
```
`-i` translates numbers into names. Three people opened the file, all with `uid=root`, because they used `sudo`. Two fields help:

- `a2` has the options for opening the file. `O_RDONLY` only reads; `O_WRONLY|O_CREAT|O_TRUNC` writes
- `auid` is the audit ID. It is set at the login and stays the same, even after `sudo` or `su`

The line with `O_WRONLY` shows `auid=jonas`, `exe=/usr/bin/sed` and `ses=74`.

### Where was this session started?
```bash
ssh server01 'sudo ausearch -if /var/log/audit/audit.log -m USER_LOGIN --session 74 -i'
```
`jonas` was logged in twice. Only the session with the number `74` belongs to the change, and it comes from `198.51.100.8`.

### Write down the values
```bash
ssh server01 'tee /home/admin/change.txt' <<'EOF'
user=jonas
program=/usr/bin/sed
time=13:38:37
address=198.51.100.8
EOF
```

### Good to know
- On a real server, this rule records the changes: `auditctl -w /etc/shop -p wa -k shop-config`.
- The address is not the usual one of `jonas`. Perhaps somebody else used the account. The log shows which login was used, not who was at the keyboard.
