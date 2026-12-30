#!/bin/bash
# Validate the command of the CronJob. It can run through a shell or call find directly,
# and can be split between command and args in any way that runs the same command.

CRONJOB_NAME="log-cleaner"
NAMESPACE="workloads"

CONTAINER=$(kubectl get cronjob "$CRONJOB_NAME" -n "$NAMESPACE" -o json 2>/dev/null | jq -c '.spec.jobTemplate.spec.template.spec.containers[0]')
if [[ -z "$CONTAINER" ]]; then
    echo "❌ Error: CronJob '$CRONJOB_NAME' not found in namespace '$NAMESPACE'"
    exit 1
fi

# In a shell the quotes around *.log are not part of the argument, without a shell they would be
if jq -e '
    ["/var/log", "-type", "f", "-name", "*.log", "-mtime", "+7", "-delete"] as $expected
    | ((.command // []) + (.args // [])) as $words
    | (if ($words[0] // "" | test("^(/bin/)?(sh|ash)$")) and ($words[1] // "" | test("^-[a-z]*c$"))
       then ($words[2] // "" | gsub("[\"\u0027\\\\;]"; "") | [splits("\\s+") | select(. != "")])
       else $words end)
    | (.[0] // "" | test("^(/usr)?(/bin/)?find$")) and .[1:] == $expected' <<< "$CONTAINER" > /dev/null; then
    echo "✅ Success: CronJob '$CRONJOB_NAME' has the correct command"
    exit 0
else
    echo "❌ Error: CronJob '$CRONJOB_NAME' does not have the correct command"
    echo "Actual command: $(jq -c '.command' <<< "$CONTAINER")"
    echo "Actual args: $(jq -c '.args' <<< "$CONTAINER")"
    exit 1
fi
