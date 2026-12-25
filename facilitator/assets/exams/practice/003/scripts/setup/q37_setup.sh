#!/bin/bash
# Question 37: Let Pods prove who they are with Cilium

kubectl create namespace mesh-bank
kubectl apply -f - <<'EOF'
apiVersion: apiextensions.k8s.io/v1
kind: CustomResourceDefinition
metadata: {name: ciliumnetworkpolicies.cilium.io}
spec:
  group: cilium.io
  scope: Namespaced
  names: {plural: ciliumnetworkpolicies, singular: ciliumnetworkpolicy, kind: CiliumNetworkPolicy, shortNames: [cnp]}
  versions:
    - name: v2
      served: true
      storage: true
      schema:
        openAPIV3Schema:
          type: object
          properties:
            spec:
              type: object
              required: [endpointSelector]
              properties:
                description: {type: string}
                endpointSelector:
                  type: object
                  description: The Pods this policy applies to
                  properties: {matchLabels: {type: object, additionalProperties: {type: string}}}
                ingress:
                  type: array
                  description: Connections that the Pods accept
                  items:
                    type: object
                    properties:
                      fromEndpoints:
                        type: array
                        description: The Pods that may connect
                        items: {type: object, properties: {matchLabels: {type: object, additionalProperties: {type: string}}}}
                      toPorts:
                        type: array
                        items:
                          type: object
                          properties:
                            ports:
                              type: array
                              items: {type: object, required: [port], properties: {port: {type: string}, protocol: {type: string, enum: [TCP, UDP, SCTP, ANY]}}}
                      authentication:
                        type: object
                        description: Whether both sides have to prove who they are
                        required: [mode]
                        properties: {mode: {type: string, enum: [disabled, required, test-always-fail]}}
EOF
kubectl wait crd ciliumnetworkpolicies.cilium.io --for=condition=Established --timeout=30s
