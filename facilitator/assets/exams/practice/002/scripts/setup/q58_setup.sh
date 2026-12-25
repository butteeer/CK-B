#!/bin/bash
# Question 58: Read what happened during the night

mkdir -p /tmp/exam/events
kubectl create namespace night-shift
apply() {
  jq -nc --arg name "$1" --arg pod "$2" --arg type "$3" --arg reason "$4" --arg message "$5" --arg last "$6" --argjson count "$7" '
    {apiVersion: "v1", kind: "Event", metadata: {name: $name, namespace: "night-shift"},
     involvedObject: {apiVersion: "v1", kind: "Pod", name: $pod, namespace: "night-shift"},
     type: $type, reason: $reason, message: $message, count: $count, firstTimestamp: $last, lastTimestamp: $last,
     source: {component: "kubelet"}}'
}
at() { date -u -d "$1 minutes ago" +%Y-%m-%dT%H:%M:%SZ; }
# The order in which the events are created is not the order in which they happened
{
  apply packer.e3 packer-6d9f Warning FailedMount 'MountVolume.SetUp failed for volume "labels" : configmap "label-templates" not found' "$(at 210)" 6
  apply sorter.e1 sorter-58c7 Warning BackOff 'Back-off restarting failed container sorter' "$(at 95)" 187
  apply loader.e2 loader-7b44 Normal Pulled 'Container image "registry.example/loader:2.1" already present on machine' "$(at 160)" 240
  apply scanner.e4 scanner-9c1d Warning Unhealthy 'Readiness probe failed: HTTP probe failed with statuscode: 503' "$(at 300)" 12
  apply weigher.e5 weigher-44fa Warning FailedScheduling '0/3 nodes are available: 3 Insufficient memory.' "$(at 130)" 9
  apply loader.e6 loader-7b44 Normal Started 'Started container loader' "$(at 40)" 1
} > /tmp/exam/.events.json
kubectl create -f /tmp/exam/.events.json
