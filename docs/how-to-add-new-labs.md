# Contributing Labs to CK-B Simulator

This guide explains how to create and contribute your own practice labs for the CK-B Simulator. By following these steps, you can create custom assessment scenarios for Kubernetes certification preparation (CKAD, CKA, CKS) or other container-related topics.

## Lab Structure Overview

Each lab in CK-B Simulator consists of:

1. **Lab Entry** in the main labs registry
2. **Configuration File** for lab settings
3. **Assessment File** containing questions and verification steps
4. **Setup and Verification Scripts** to prepare environments and validate student solutions
5. **Answers File** with solution documentation

# Considerations Before Creating a Lab
1. The cluster will consist of one control-plane node and multiple worker nodes.
2. SSH access to the nodes is not provided, which may restrict the development of labs that require access to Kubernetes internals or node internals.
3. All setup scripts will be executed simultaneously, so ensure that the questions are independent of each other.
4. Limit the setup to a maximum of two worker nodes to reduce system resource consumption during the exam.
5. When creating files in the cluster, use the /tmp/exam directory. This directory will be created during setup and removed during cleanup.


## Step 1: Create Lab Directory Structure

First, create a directory structure for your lab using this pattern:

```
facilitator/
└── assets/
    └── exams/
        └── [category]/
            └── [id]/
                ├── config.json
                ├── assessment.json
                ├── answers.md
                └── scripts/
                    ├── setup/
                    │   └── [setup scripts]
                    └── validation/
                        └── [verification scripts]
```

Where:
- `[category]` is the certification type (e.g., `ckad`, `cka`, `cks`, `other`)
- `[id]` is a numeric identifier (e.g., `001`, `002`)

For example, to create a new CKAD lab with ID 003:
```
facilitator/assets/exams/ckad/003/
```

## Step 2: Create Configuration File

Create a `config.json` file in your lab directory with the following structure:

```json
{
  "lab": "ckad-003",
  "workerNodes": 1,
  "answers": "assets/exams/ckad/003/answers.md",
  "questions": "assessment.json",
  "totalMarks": 100,
  "lowScore": 40,
  "mediumScore": 60,
  "highScore": 90
}
```

Parameters:
- `lab`: Unique identifier for the lab (should match directory structure)
- `workerNodes`: Number of worker nodes required for this lab
- `answers`: Path to answers markdown file
- `questions`: sessment JSON filename
- `totalMarks`: Maximum possible score
- `lowScore`, `mediumScore`, `highScore`: Score thresholds for result categorization

## Step 3: Create Assessment File

Create an `assessment.json` file that defines questions, namespaces, and verification steps:

```json
{
  "questions": [
    {
      "id": "1",
      "namespace": "default",
      "machineHostname": "node01",
      "question": "Create a deployment named `nginx-deploy` with 3 replicas using the nginx:1.19 image.\n\nEnsure the deployment is created in the `default` namespace.",
      "concepts": ["deployments", "replication"],
      "verification": [
        {
          "id": "1",
          "description": "Deployment exists",
          "verificationScriptFile": "q1_s1_validate_deployment.sh",
          "expectedOutput": "0",
          "weightage": 2
        },
        {
          "id": "2",
          "description": "Deployment has 3 replicas",
          "verificationScriptFile": "q1_s2_validate_replicas.sh",
          "expectedOutput": "0",
          "weightage": 1
        },
        {
          "id": "3",
          "description": "Deployment uses correct image",
          "verificationScriptFile": "q1_s3_validate_image.sh",
          "expectedOutput": "0",
          "weightage": 1
        }
      ]
    }
    // Add more questions...
  ]
}
```

Each question should include:
- `id`: Unique question identifier
- `namespace`: Kubernetes namespace for the question
- `machineHostname`: The hostname to display for SSH connection
- `question`: The actual task description with formatting:
  - Use `\n` for line breaks to improve readability
  - Put code references, commands, or file paths in backtick (e.g., `nginx:1.19`) which will be highlighted in the UI
  - Put the contents of files and other longer code between two lines with three backticks. HTML is not supported, it is shown as text
  - Structure your question with clear paragraphs separated by blank lines
- `concepts`: Array of concepts/topics covered
- `verification`: Array of verification steps

These fields are optional. They are used on the Practice page, where every question can be solved on its own:
- `title`: Short title. Without it, the title comes from `answers.md` (`## Question 1: Title`)
- `topic`: Topic to filter by. Use one that exists if it fits: `Cluster maintenance`, `Configuration`, `Docker`, `Helm and Kustomize`, `Networking`, `Observability`, `Scheduling`, `Security`, `Storage`, `Supply chain`, `Threat detection`, `Troubleshooting` or `Workloads`. Without it, the topic is chosen from `concepts`
- `category` and `difficulty`: Only needed when they differ from the lab's own
- `source`: Only if the question is based on someone else's work: `{ "name": "owner/project", "url": "https://...", "license": "MIT" }`. The app shows it with the question
- `practice`: Set to `false` if the question needs the result of another question. It is then only used in the full exam
- `needs` and `start`: For questions about the machines of a cluster, see [Questions with Virtual Machines](#questions-with-virtual-machines)

Each verification step includes:
- `id`: Unique step identifier
- `description`: Human-readable description of what's being checked
- `verificationScriptFile`: Script file path to validate the step (present in /scripts/validation directory)
- `expectedOutput`: Expected return code (usually "0" for success)
- `weightage`: Point value for this verification step

## Step 4: Create Setup and Verification Scripts

The CK-B Simulator uses two types of scripts:

### Setup Scripts

Create setup scripts in the `scripts/setup/` directory to prepare the environment for each question. These scripts run before the student starts the exam to ensure the necessary resources are available.

Example setup script (`scripts/setup/q1_setup.sh`):

```bash
#!/bin/bash
# Setup environment for Question 1

# Create namespace if it doesn't exist
kubectl create namespace default --dry-run=client -o yaml | kubectl apply -f -

# Create any prerequisite resources
kubectl apply -f - <<EOF
apiVersion: v1
kind: ConfigMap
metadata:
  name: nginx-config
  namespace: default
data:
  nginx.conf: |
    server {
      listen 80;
      server_name localhost;
      location / {
        root /usr/share/nginx/html;
        index index.html;
      }
    }
EOF

echo "Environment setup complete for Question 1"
exit 0
```

### Verification Scripts

Create verification scripts in the `scripts/validation/` directory to validate student solutions. Each script should:

1. Check a specific aspect of the solution
2. Return exit code 0 for success, non-zero for failure
3. Output useful information for student feedback
4. Fail when the object doesn't exist. `jq -e` (version 1.6 on the terminal machine) succeeds without any input, so read the object first: `pod=$(kubectl get pod web -o json) || exit 1`

Example verification script (`scripts/validation/q1_s1_validate_deployment.sh`):

```bash
#!/bin/bash
# Check if deployment exists

DEPLOYMENT_NAME="nginx-deploy"
NAMESPACE="default"

kubectl get deployment $DEPLOYMENT_NAME -n $NAMESPACE &> /dev/null
if [ $? -eq 0 ]; then
  echo "✅ Deployment '$DEPLOYMENT_NAME' exists in namespace '$NAMESPACE'"
  exit 0
else
  echo "❌ Deployment '$DEPLOYMENT_NAME' not found in namespace '$NAMESPACE'"
  exit 1
fi
```

## Step 5: Create Answers File

Create an `answers.md` file containing solutions to your questions. This file will be displayed directly to students when they view the exam answers.

Focus on providing clear, educational solutions with detailed explanations. The file is rendered as standard Markdown, so you can use all Markdown formatting features. Include complete solution commands, explanations of why certain approaches work, and any relevant tips or best practices.

For each question, provide the question text as a heading followed by a comprehensive solution that would help someone understand not just what to do but why that approach is correct.

## Step 6: Register Your Lab

Finally, add your lab to the main `labs.json` file:

```json
{
  "labs": [
    // ... existing labs ...
    {
      "id": "ckad-003",
      "assetPath": "assets/exams/ckad/003",
      "name": "CKAD Practice Lab - Advanced Deployments",
      "category": "CKAD",
      "description": "Practice advanced deployment patterns and strategies",
      "warmUpTimeInSeconds": 60,
      "difficulty": "medium"
    }
  ]
}
```

Parameters:
- `id`: Unique identifier (should match directory structure)
- `assetPath`: Path to lab resources
- `name`: Display name for the lab
- `category`: Lab category (CKAD, CKA, CKS, etc.)
- `description`: Brief description of the lab content
- `warmUpTimeInSeconds`: How long the setup usually takes. People see it before they start and while they wait, so measure it, and round it to full minutes
- `difficulty`: Difficulty level (easy, medium, hard)

## Adding a Single Practice Question

You don't need a whole exam to contribute. Add your question to one of these sets: `facilitator/assets/exams/practice/002` for CKA, `003` for CKS, `004` for Linux, `005` for networking, `006` for security, `007` for Ansible, `008` for Terraform, `009` for questions about several areas, `010` for questions that need [virtual machines](#questions-with-virtual-machines), and `001` for everything else:

1. Add it to `assessment.json` with its own `title`, `category`, `difficulty` and `topic`
2. Add `scripts/setup/qN_setup.sh` and the validation scripts
3. Add the solution to `answers.md` under `## Question N: Title`, with commands that can be run as they are

Labs with `"practiceOnly": true` in `labs.json` appear on the Practice page but not in the list of exams.

A practice question must work by itself:
- The setup script creates everything the question needs. The cluster is cleaned before each question
- It scores 0 before anything is solved. Watch out for checks that also pass when an object does not exist
- It gets the full score after running your solution
- The setup script ends with exit code 0 when everything is ready, and with another one when something failed. CK-B then doesn't open the question, because it could not be solved or would give points for nothing
- Files belong in `/tmp/exam/<topic>/`, or in `/opt/practice/` if they cannot be in `/tmp`. Both are removed before the next question, and so are programs that were started from `/opt/practice/`
- If the setup changes the configuration of CoreDNS, it first saves a copy as the ConfigMap `coredns-original` in `kube-system`. The original is then restored before the next question

### Questions with Virtual Machines

Some tasks need real nodes, for example repairing a kubelet, restoring etcd or upgrading a cluster. Add `"needs": "vm"` to such a question. It gets three virtual machines with Ubuntu 24.04 and a cluster made by kubeadm: the control plane `cp1`, and the nodes `worker1` and `worker2`. People who practice with containers see the question with a lock, and the daily challenge never picks it. Use it only when containers are not enough, because not every computer can run virtual machines. Full exams always run in containers.

- **Start**: `"start"` names the state of the machines. Without it, they have a finished cluster with Kubernetes 1.37. `"upgrade"` is a cluster with 1.36, and the nodes already have the images for the upgrade to 1.37. `"empty"` are three nodes with all programs installed, but without a cluster
- **Access**: Setup and check scripts run on the terminal, like for other questions. They reach a node with `ssh cp1 sudo ...`. In a loop, use `ssh -n`, or it swallows the rest of the script. `kubectl` uses the cluster of the machines
- **Faults**: Kubernetes needs up to a minute to notice a broken node. A setup should wait until the fault is visible, and fail when it never is
- **Reset**: The machines go back to their saved state before every question, so a setup doesn't have to clean anything on them
- **Shared functions**: In `practice/010`, `. "$(dirname "$0")/../vm.sh"` loads functions for all scripts of this set: `on` runs commands on a node, `broken` waits until a node is `NotReady`, `test_pod` starts a Pod on a node, and `has` checks JSON and fails without any input. `download` fetches a file with a fixed checksum and keeps it for the next time. Use it only for tools that are not on the machines, because the question then needs the internet

The versions and the saved states are in `vm-cluster/vmctl.py`, and the programs on the nodes in `vm-cluster/guest/node.sh`.

### Questions with Servers or Networks

Questions of the sets `004` to `009` do not need Kubernetes. These helpers give them their own machines and tools. Everything is removed before the next question.

- **Servers**: `practice-machines start server01` in a setup script starts a small Ubuntu server. The user logs in with `ssh server01` and can use `sudo` there. Options for `docker run` can follow the name, for example `--network shop --ip 10.71.0.10`. Checks use `docker exec server01 ...`. A server has no `systemctl`
- **Networks**: In `practice/005`, `. "$(dirname "$0")/network.sh"` loads the functions `machine`, `cable`, `address`, `plug` and `web`, which build a network from network namespaces. Questions 4 and 12 in `practice/005` are good examples. Checks use `ip netns exec <machine> ...`
- **Ansible and OpenTofu**: `ansible`, `tofu` and `terraform` (the same program as `tofu`) are installed on the terminal. The providers `hashicorp/local`, `hashicorp/random` and `kreuzwerker/docker` are there too, so `tofu init` works without the internet. If a question needs another provider, add it to `jumphost/automation/download.sh`. `practice-machines image` makes the image `practice-server` available for containers that the user creates. The file `project.sh` in `practice/007` and `practice/008` prepares an empty project for a setup, and the one for the checks works in a copy, so that the user's project is never changed

Never change the network, the firewall or the users of the terminal itself. They are not restored before the next question.

Write your own questions. Don't copy them from other platforms or from the real exams. If you adapt an exercise from a project whose license allows it (MIT or Apache-2.0, for example), fill in `source` and add the project to `THIRD_PARTY_NOTICES.md`. A public repository without a license does not allow it.

## Best Practices

1. **Realistic Scenarios**: Design questions that mimic real certification exam tasks
2. **Clear Instructions**: Write concise, unambiguous question descriptions
3. **Thorough Verification**: Create scripts that verify all aspects of the solution
4. **Comprehensive Answers**: Provide complete, educational solutions
5. **Progressive Difficulty**: Arrange questions from simple to complex
6. **Namespaces**: Use separate namespaces for different questions to avoid conflicts
7. **Resource Requirements**: Keep resource requirements reasonable

## Testing Your Lab

Before submitting your lab:

1. Build and deploy the simulator with your new lab
2. Go through each question as a student would
3. Verify that all verification scripts work correctly
4. Ensure the answers solve the questions as expected
5. Check that scoring and evaluation work properly

## Contribution Process

1. Fork the CK-B Simulator repository
2. Add your lab following these guidelines
3. Test thoroughly
4. Submit a pull request with a description of your lab

Thank you for contributing to the CK-B community! 