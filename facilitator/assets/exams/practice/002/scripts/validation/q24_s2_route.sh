#!/bin/bash
# The HTTPRoute sends both paths to the right Services

route=$(kubectl get httproutes.gateway.networking.k8s.io booking -n booking -o json) || exit 1
jq -e 'def to(path; name; port): any(.spec.rules[]; any(.matches[]; .path.type == "PathPrefix" and .path.value == path and .headers == null) and [.backendRefs[] | [.name, .port]] == [[name, port]]);
  any(.spec.parentRefs[]; .name == "booking") and .spec.hostnames == ["booking.example"] and to("/"; "web"; 80) and to("/api"; "api"; 8080)' <<< "$route"
