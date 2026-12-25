#!/bin/bash
# Question 7: Work with a resource type you do not know

mkdir -p /tmp/exam/crd
kubectl create namespace platform
kubectl apply -f - <<'EOF'
apiVersion: apiextensions.k8s.io/v1
kind: CustomResourceDefinition
metadata:
  name: managedstores.platform.example
spec:
  group: platform.example
  scope: Namespaced
  names: {plural: managedstores, singular: managedstore, kind: ManagedStore, shortNames: [mst]}
  versions:
    - name: v1beta1
      served: true
      storage: true
      schema:
        openAPIV3Schema:
          type: object
          properties:
            spec:
              type: object
              required: [engineType, memberCount, volumeSize]
              properties:
                engineType:
                  type: string
                  description: Database engine to run
                  enum: [postgres, mysql]
                memberCount:
                  type: integer
                  description: Number of copies of the database
                  minimum: 1
                volumeSize:
                  type: string
                  description: Storage for each copy, for example 5Gi
EOF
