#!/bin/bash
# Namespace and Pod label are required together

policy=$(kubectl get networkpolicy db-access -n data -o json) || exit 1
jq -e '.spec | .podSelector.matchLabels == {"app": "db"} and (.policyTypes | index("Ingress") != null) and (.ingress | length) == 1
  and (.ingress[0].from | length) == 1
  and .ingress[0].from[0].podSelector.matchLabels == {"tier": "backend"}
  and .ingress[0].from[0].namespaceSelector.matchLabels == {"kubernetes.io/metadata.name": "web"}
  and (.ingress[0].ports | length) == 1 and .ingress[0].ports[0].port == 80' <<< "$policy"
