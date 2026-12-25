#!/bin/bash
# Question 36: Only allow encrypted connections with Istio

kubectl create namespace mesh-shop
kubectl label namespace mesh-shop istio-injection=enabled
kubectl apply -f - <<'EOF'
apiVersion: apiextensions.k8s.io/v1
kind: CustomResourceDefinition
metadata: {name: peerauthentications.security.istio.io}
spec:
  group: security.istio.io
  scope: Namespaced
  names: {plural: peerauthentications, singular: peerauthentication, kind: PeerAuthentication, shortNames: [pa]}
  versions:
    - name: v1
      served: true
      storage: true
      schema:
        openAPIV3Schema:
          type: object
          properties:
            spec:
              type: object
              description: Which connections the proxy of a Pod accepts
              properties:
                selector:
                  type: object
                  description: The Pods this applies to. Without it, all Pods of the namespace.
                  properties: {matchLabels: {type: object, additionalProperties: {type: string}}}
                mtls:
                  type: object
                  description: Mutual TLS for all ports
                  properties: {mode: {type: string, enum: [UNSET, DISABLE, PERMISSIVE, STRICT]}}
                portLevelMtls:
                  type: object
                  description: Exceptions for single ports of the Pod. The key is the number of the port.
                  additionalProperties: {type: object, properties: {mode: {type: string, enum: [UNSET, DISABLE, PERMISSIVE, STRICT]}}}
EOF
kubectl wait crd peerauthentications.security.istio.io --for=condition=Established --timeout=30s
