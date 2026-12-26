#!/bin/bash
# Closes everything on the desktop, removes what the user left, and starts a new
# desktop session. Runs when an exam or practice session starts or ends.

CLEAN=/usr/local/share/clean-machine
VNC_DISPLAY="${VNC_DISPLAY:-:1}"
if [ ! -d "$CLEAN/headless" ]; then
  echo "ERROR: $CLEAN is missing, nothing was reset"
  exit 1
fi

vncserver -kill "$VNC_DISPLAY" > /dev/null 2>&1

# Programs that can outlive the desktop, and write files or history when they exit
ps -eo pid=,tty= | awk '$2 != "?" {print $1}' | xargs -r kill -KILL 2> /dev/null
pkill -KILL -u candidate
pkill -KILL -x 'firefox|firefox-bin|crashhelper|xfce4-terminal|xclip|ssh-agent|gpg-agent'

# .vnc has the settings of the VNC server, which are written when the container starts
find "$HOME" -mindepth 1 -maxdepth 1 ! -name .vnc -exec rm -rf {} +
find /home/candidate -mindepth 1 -delete
find /tmp -mindepth 1 -maxdepth 1 ! -name agent.py ! -name .X11-unix ! -name .ICE-unix -exec rm -rf {} +
cp -a "$CLEAN/headless/." "$HOME/"
cp -a "$CLEAN/candidate/." /home/candidate/

exec vncserver "$VNC_DISPLAY"
