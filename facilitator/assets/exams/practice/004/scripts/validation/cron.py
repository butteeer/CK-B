#!/usr/bin/python3
"""Run the jobs of admin's crontab the way cron does it, and print today's report.

Waiting for cron would take up to a minute."""
import datetime
import re
import subprocess
import sys


def run(command, user="root", text=""):
    return subprocess.run(["docker", "exec", "-i", "-u", user, "-w", "/home/admin", "server01", *command],
                          input=text, capture_output=True, text=True)


if run(["pgrep", "-x", "cron"]).returncode:
    sys.exit("cron is not running")

report = f"/home/admin/reports/stock-{datetime.datetime.now(datetime.timezone.utc):%Y-%m-%d}.txt"
run(["mv", report, report + ".before"])
settings = {"SHELL": "/bin/sh", "PATH": "/usr/bin:/bin", "HOME": "/home/admin", "LOGNAME": "admin"}
for line in run(["crontab", "-u", "admin", "-l"]).stdout.splitlines():
    line = line.strip()
    setting = re.match(r"(\w+)\s*=\s*(.*)$", line)
    job = re.match(r"(?:\*|\*/1)(?:\s+\*){4}\s+(.*)$", line)
    if setting:
        settings[setting[1]] = setting[2].strip().strip("\"'")
    elif job:
        # An unescaped % ends the command. The rest is its input.
        command, *rest = re.split(r"(?<!\\)%", job[1])
        command = command.replace("\\%", "%")
        run(["env", "-i", *[f"{k}={v}" for k, v in settings.items()], settings["SHELL"], "-c", command], "admin", "\n".join(rest))

result = run(["cat", report])
if result.returncode:
    run(["mv", report + ".before", report])
    sys.exit("The job did not create the report of today")
run(["rm", "-f", report + ".before"])
print(result.stdout, end="")
