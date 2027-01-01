# Linux Practice Questions - Solutions

Each solution runs on the server. Log in first with `ssh server01`.

## Question 1: Find the clients behind the errors

`awk` splits every line at the spaces. In this log, field 1 is the address and field 9 is the status code. That is safer than `grep 500`, which would also find sizes and paths with that number.

### Count, sort and cut
```bash
awk '$9 >= 500 && $9 <= 599 {count[$1]++} END {for (address in count) print count[address], address}' /var/log/nginx/shop.log \
  | sort -rn | head -5 > ~/top-errors.txt
```
`count[$1]++` keeps one counter per address. `sort -rn` sorts by number, the largest first.

### Check your work
```bash
cat ~/top-errors.txt
```
The first line is `61 203.0.113.41`.

### Good to know
- To see which field is which, number the fields of one line: `head -1 /var/log/nginx/shop.log | tr ' ' '\n' | nl`
- `awk '{print $1}' | sort | uniq -c | sort -rn` does the same in small steps. `uniq -c` only counts neighbours, so the first `sort` is necessary.

## Question 2: Create an account for deployments

### Create the user
```bash
sudo useradd --uid 1500 --create-home --home-dir /srv/deploy --shell /bin/bash --groups release deploy
```
`--create-home` is the option that is easily forgotten: without it, the folder is only written down, not created. Without `--gid`, Ubuntu creates a main group with the name of the user.

### Limit the age of the password
```bash
sudo chage --maxdays 90 --warndays 14 deploy
```

### Check your work
```bash
id deploy
getent passwd deploy
sudo chage -l deploy
```

### Good to know
- For a user that exists already, use `sudo usermod -aG release deploy`. Without `-a`, the user loses all other groups.

## Question 3: Back up a website without its cache

### Create the archive
```bash
sudo tar -C /srv -czf /backup/website.tar.gz --exclude='website/cache' website
```
- `-C /srv` changes the folder first, so the paths start with `website/` and not with `srv/website/`
- `--exclude='website/cache'` matches only this folder. A plain `--exclude=cache` would also leave out `website/docs/cache`
- `sudo` is necessary because only root can read `.settings`

### Check your work
```bash
tar -tvzf /backup/website.tar.gz
```
The list has `website/.settings` and `website/docs/cache/about.html`, with their owners.

### Good to know
- tar always stores owners and permissions. When root unpacks an archive, they are restored. A normal user becomes the owner of all files instead.

## Question 4: Share a folder with a team

Normal permissions are not enough here. With `umask 022`, a new file is only writable for its owner, and there is no place for a second user like `auditor`. Access control lists (ACLs) solve both: a **default** ACL on a folder is passed on to everything that is created in it.

### Group and setgid
```bash
sudo chgrp -R design /srv/projects/brochure
sudo chmod -R u=rwX,g=rwX,o= /srv/projects/brochure
sudo find /srv/projects/brochure -type d -exec chmod g+s {} +
```
The setgid bit (`g+s`) on a folder gives new files the group of the folder. The capital `X` means: only folders can be entered, files do not become programs.

### ACLs for now and for later
```bash
sudo setfacl -R -m g:design:rwX,u:auditor:rX /srv/projects/brochure
sudo setfacl -R -d -m u::rwX,g::rwX,g:design:rwX,u:auditor:rX,o::- /srv/projects/brochure
```
The first line changes what exists. The second one, with `-d`, sets the defaults for new files. Where a default ACL exists, the umask is not used.

### Check your work
```bash
getfacl /srv/projects/brochure
sudo -u amira touch /srv/projects/brochure/new.txt
sudo -u jonas sh -c 'echo works > /srv/projects/brochure/new.txt'
sudo -u auditor cat /srv/projects/brochure/new.txt
sudo rm /srv/projects/brochure/new.txt
```

### Good to know
- A `+` at the end of the permissions in `ls -l` shows that a file has an ACL.

## Question 5: Repair a job that only fails in cron

cron does not start commands like a terminal does. Two differences matter here.

### Cause 1: the percent sign
```bash
crontab -l
```
In a crontab, `%` has a special meaning: it ends the command, and the rest becomes its input. So cron runs only `... stock-$(date +`, which the shell cannot read. That is why there is not even an error log. Write `\%`:
```bash
crontab -l | sed 's/+%F/+\\%F/' | crontab -
```
In the exam, `crontab -e` is easier.

### Cause 2: the PATH
Now there is a report, but it is not complete, and `reports/errors.log` says `stockctl: command not found`. `stockctl` is in `/opt/stock/bin`. Your terminal knows this folder from `.bashrc`, but cron does not read that file. Its `PATH` is only `/usr/bin:/bin`. Set it in the crontab:
```bash
(echo 'PATH=/usr/local/bin:/usr/bin:/bin:/opt/stock/bin'; crontab -l) | crontab -
```
You could also write the full path `/opt/stock/bin/stockctl` in the script.

### Check your work
```bash
crontab -l
```
After a minute, `cat ~/reports/stock-$(date +%F).txt` shows the complete report.

### Good to know
- To try a command with the environment of cron: `env -i HOME=$HOME PATH=/usr/bin:/bin sh -c '<command>'`

## Question 6: Rotate a log that grows without end

### Write the rule
```bash
sudo tee /etc/logrotate.d/shop > /dev/null <<'EOF'
/var/log/shop/orders.log {
    size 1M
    rotate 5
    compress
    create 640 shop adm
    missingok
    postrotate
        kill -USR1 $(cat /run/shop/orders.pid)
    endscript
}
EOF
```
- `size 1M` looks only at the size, not at the time
- `create` is necessary, because the program may not create files in this folder
- Without `postrotate`, the program would go on writing to the old file: it keeps the file open, and renaming does not change that

### Test and use it
```bash
sudo logrotate --debug /etc/logrotate.d/shop
sudo logrotate /etc/logrotate.conf
```
`--debug` only shows what would happen. The second command is the one that the system runs every day.

### Check your work
```bash
ls -l /var/log/shop
sleep 2; tail -2 /var/log/shop/orders.log
```
There is a small `orders.log` with new lines, and `orders.log.1.gz`.

### Good to know
- `copytruncate` is for programs that cannot open their log again. It copies the log and then empties it. Lines that are written between these two steps are lost.

## Question 7: Free space that nobody can see

A deleted file only disappears when no process has it open any more. Until then it uses space, but it has no name, so `ls` and `du` cannot find it.

### Find the deleted file
```bash
sudo lsof +L1 /data
```
`+L1` lists open files with no name left. `export-worker` keeps `/data/export.tmp (deleted)` open, about 60 MB. The column `FD` shows its number: `3w` is file 3, open for writing.

### Empty it without stopping the process
```bash
pid=$(pgrep -o -f export-worker)
sudo truncate -s 0 /proc/$pid/fd/3
```
`/proc/<pid>/fd` has a link to every open file of a process. It still works for deleted files. Ending the process would free the space too, but here it must keep running.

### Check your work
```bash
df -h /data
pgrep -a -f export-worker
```

### Good to know
- The usual case is a log file that somebody deleted with `rm`. Empty such a file with `truncate -s 0` instead, then this problem does not happen.

## Question 8: Repair a script that breaks on spaces

The shell splits everything that is not in quotes at spaces, and then replaces `*` and `?` with matching file names. The loop over `$(find ...)` can therefore never work with such names, no matter how many quotes come later.

### Repair the script
```bash
cat > /usr/local/bin/archive-invoices <<'EOF'
#!/bin/bash
# Moves all PDF files below FROM to TO/<year of the last change>
# Usage: archive-invoices FROM TO

count=0
while IFS= read -r -d '' file; do
  year=$(date -r "$file" +%Y)
  mkdir -p "$2/$year"
  mv "$file" "$2/$year/"
  count=$((count + 1))
done < <(find "$1" -name '*.pdf' -print0)
echo "$count files moved"
EOF
```
- `-print0` and `read -d ''` separate the names with a zero byte, the only character that a path cannot contain
- `'*.pdf'` needs quotes too. Otherwise the shell replaces it with the PDF files of the current folder
- `done < <(...)` keeps the loop in the same shell. After a pipe (`find | while`), the counter would be 0 at the end

### Move the invoices
```bash
archive-invoices /srv/invoices/inbox /srv/invoices/archive
```

### Check your work
```bash
find /srv/invoices -type f
```
Only `read me.txt` is left in the inbox.

## Question 9: Find out why a program stops

`strace` shows every request of a program to the kernel. When a program hides its error, look for the last requests that failed.

### First cause
```bash
sudo strace -u stock -e trace=file stock-sync 2>&1 | tail -4
```
`openat(AT_FDCWD, "/etc/stock-sync/main.conf", O_RDONLY) = -1 EACCES (Permission denied)`: the user `stock` may not read the settings. Give only this user access:
```bash
sudo chown root:stock /etc/stock-sync/main.conf
sudo chmod 640 /etc/stock-sync/main.conf
```

### Second cause
```bash
sudo strace -u stock -e trace=file stock-sync 2>&1 | tail -4
```
Now it says `"/var/lib/stock-sync/spool/last-run", O_WRONLY|O_CREAT|O_TRUNC, 0666) = -1 ENOENT (No such file or directory)`. The program can create the file, but not the folder:
```bash
sudo install -d -o stock -g stock /var/lib/stock-sync/spool
```

### Check your work
```bash
sudo -u stock stock-sync
ls -l /etc/stock-sync/main.conf
```
It prints `stock-sync: Hamburg is up to date`.

### Good to know
- `EACCES` means that permissions are missing, `ENOENT` that the file or a folder on the way to it does not exist.
- `-u stock` matters: as root, the first error would not appear at all.

## Question 10: Repair a damaged file system

The superblock describes the whole file system. ext4 keeps copies of it. `e2fsck` tries the first copy by itself, but that one is damaged too, so you have to name another one.

### Find the other copies
```bash
mke2fs -n -b 1024 /srv/disks/photos.img
```
`-n` is important: the command only **shows** what it would do. Without it, you would create a new, empty file system. The copies are in the blocks 8193, 24577, 40961 and 57345.

### Repair it with the second copy
```bash
e2fsck -y -b 24577 -B 1024 /srv/disks/photos.img
e2fsck -f -y /srv/disks/photos.img
```
The first run also writes a new main superblock. Its exit code is not 0, because it corrected errors. The second run finds nothing any more.

### Copy the file
```bash
debugfs -R 'dump /index.txt /home/admin/index.txt' /srv/disks/photos.img
```

### Check your work
```bash
debugfs -R 'ls -l /2026' /srv/disks/photos.img
cat ~/index.txt
```

### Good to know
- Before a repair on a real disk, make a copy with `dd` or `ddrescue` and work with the copy.

## Question 11: Give a program its library back

### What is missing?
```bash
ldd /opt/ledger/bin/ledger
sudo find / -name 'libledger*' -not -path '/proc/*' -ls 2>/dev/null
```
`libledger.so.2 => not found`. There are two candidates. The one in `/usr/local/lib/old` has the right name, but it is only a link to version 1.4. The real version 2 is `/opt/ledger/vendor/lib/libledger.so.2.1`.

### Tell the loader about the folder
```bash
echo /opt/ledger/vendor/lib | sudo tee /etc/ld.so.conf.d/ledger.conf
sudo ldconfig
```
`ldconfig` reads the name that is stored in the library, creates the link `libledger.so.2` and updates the cache that all programs use.

### Check your work
```bash
ldconfig -p | grep ledger
env -i /usr/local/bin/ledger
```

### Good to know
- `LD_LIBRARY_PATH` would only help in your own terminal. cron and other users would not have it.

## Question 12: Restore one exact day

An incremental archive has the files that changed, and also a list of all names that existed in each folder. In incremental mode, tar uses this list to delete what was gone by then.

### Unpack in order, and stop on Tuesday
```bash
cd /srv
for archive in notes-2026-12-13-full notes-2026-12-14 notes-2026-12-15; do
  tar -xzf /backup/$archive.tar.gz --listed-incremental=/dev/null
done
```
- The order matters: first the full backup, then every day
- Without `--listed-incremental`, tar would only add files. `prices.txt` and `ideas/boat.txt`, which were deleted on Tuesday, would be back
- When you unpack, tar does not need the file `notes.snar`. So you can write `/dev/null`

### Check your work
```bash
find /srv/notes -type f
cat /srv/notes/plan.txt
```
There are four files, and the plan is the version of Tuesday.

### Good to know
- If one archive in the row is missing or damaged, the days after it cannot be restored correctly. That is why a full backup is made again from time to time.
