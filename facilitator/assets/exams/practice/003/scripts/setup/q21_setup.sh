#!/bin/bash
# Question 21: Stop the workload behind a Falco alert

mkdir -p /tmp/exam/falco
kubectl create namespace thumbnails
names=(cropper resizer uploader); bad=${names[RANDOM % 3]}
for name in "${names[@]}"; do kubectl create deployment $name -n thumbnails --image=nginx:1.27-alpine; done
kubectl wait pods --all -n thumbnails --for=condition=Ready --timeout=90s
pod() { kubectl get pods -n thumbnails -l app=$1 -o jsonpath='{.items[0].metadata.name}'; }
n=0
alert() { # deployment priority rule command file
  n=$((n + 1))
  jq -nc --arg pod "${pods[$1]}" --arg priority "$2" --arg rule "$3" --arg command "$4" --arg file "$5" --arg time "2026-03-14T09:$(printf %02d $((n % 60))):00.000000000Z" '{time: $time, priority: $priority, rule: $rule, output: "\($time): \($priority) \($rule) (file=\($file) command=\($command) pod=\($pod))", output_fields: {"container.name": "nginx", "fd.name": $file, "k8s.ns.name": "thumbnails", "k8s.pod.name": $pod, "proc.cmdline": $command, "user.name": "root"}}'
}
declare -A pods; for name in "${names[@]}"; do pods[$name]=$(pod $name); done
{ for i in $(seq 12); do
    for name in "${names[@]}"; do
      case $((RANDOM % 3)) in
        0) alert $name Notice 'Unexpected outbound connection' 'nginx: worker process' '10.42.0.9:443';;
        1) alert $name Notice 'File created below /tmp' 'sh -c touch /tmp/cache' /tmp/cache;;
        2) alert $name Informational 'Container with old image started' 'nginx -g daemon off;' '';;
      esac
    done
    [ $i = 7 ] && alert $bad Warning 'Sensitive file opened by an unknown program' 'cat /etc/shadow' /etc/shadow
  done; } > /tmp/exam/falco/alerts.json
echo "$bad" > /tmp/exam/.bad-deployment
