#!/bin/bash
# reset-machine.sh
#
# Puts this machine back to how it was when it was built: no files, command
# history, answers or running programs of an earlier exam. Runs when an exam or
# practice session ends, and once more before the next one starts.

CLEAN=/usr/local/share/clean-machine
if [ ! -d "$CLEAN/home" ]; then
  echo "ERROR: $CLEAN is missing, nothing was reset"
  exit 1
fi

# Close open terminals first. They would write their command history when they exit.
own_terminal=$(ps -o tty= $$ | tr -d ' ')
ps -eo pid=,tty= | awk -v own="$own_terminal" '$2 != "?" && $2 != own {print $1}' | xargs -r kill -KILL 2> /dev/null

pkill -x etcd
pkill -x falco
practice-machines remove

# The home folder. .kube is a mounted volume, so only its content can go.
find /home/candidate -mindepth 1 -maxdepth 1 ! -name .kube -exec rm -rf {} +
find /home/candidate/.kube -mindepth 1 -delete
cp -a "$CLEAN/home/." /home/candidate/

find /root /srv /mnt /tmp -mindepth 1 -delete
cp -a "$CLEAN/root/." /root/

# containerd belongs to Docker, and ansible to this machine
find /opt -mindepth 1 -maxdepth 1 ! -name containerd ! -name ansible -exec rm -rf {} +

# Places in which exams ask for files or tools
rm -rf /etc/kubernetes /etc/falco /var/log/falco /etc/docker/daemon.json.backup
cp -a "$CLEAN/daemon.json" /etc/docker/daemon.json
for tool in /usr/local/bin/*; do
  grep -qxF "$(basename "$tool")" "$CLEAN/tools" || rm -rf "$tool"
done

exit 0
