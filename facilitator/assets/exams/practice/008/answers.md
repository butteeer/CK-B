# Terraform Practice Questions - Solutions

All commands run in `/tmp/exam/terraform` on the terminal. They use `tofu`; with Terraform, they are the same, if nothing else is said.

## Question 1: Repair a configuration

### Find the mistakes
```bash
cd /tmp/exam/terraform
tofu init
tofu validate
```
The first message is about a text that does not end: there is a `"` missing after the last `\n`. As long as the file cannot be read, OpenTofu cannot find the other mistakes. Repair it and run `tofu validate` again:

- `local_file` has no argument `file_name`. It is called `filename`
- The output uses `local_file.setting`, but the resource is called `local_file.settings`

### Repair them
```bash
cd /tmp/exam/terraform
sed -i -e 's/hex}\\n$/hex}\\n"/' -e 's/file_name = /filename  = /' -e 's/local_file.setting.filename/local_file.settings.filename/' main.tf
tofu init
tofu validate
```

### Apply it
```bash
cd /tmp/exam/terraform
tofu apply -auto-approve
cat shop.conf
```

### Good to know
- `tofu fmt` brings the file into the usual form. It also finds mistakes in the syntax.
- `validate` does not need access to real systems, so it is a good first step in a pipeline.

## Question 2: Refuse wrong values

### Add the rules
```bash
cd /tmp/exam/terraform
cat > main.tf <<'EOF'
variable "port" {
  type        = number
  description = "Port of the website"
  default     = 8080

  validation {
    condition     = var.port >= 1024 && var.port <= 65535
    error_message = "The port must be from 1024 to 65535."
  }
}

variable "environment" {
  type        = string
  description = "Where the website runs"

  validation {
    condition     = contains(["dev", "test", "prod"], var.environment)
    error_message = "The environment must be dev, test or prod."
  }
}

resource "local_file" "site" {
  filename = "${path.module}/site.conf"
  content  = "port=${var.port}\nenvironment=${var.environment}\n"
}
EOF
```

### Check your work
```bash
cd /tmp/exam/terraform
tofu init
tofu plan -var port=80 -var environment=dev
tofu plan -var port=8080 -var environment=production
tofu plan -var port=8080 -var environment=dev
```
Only the last one works.

### Good to know
- A variable can have several `validation` blocks, each with its own message.
- Without this, many mistakes only appear during the apply, when half of the work is already done.

## Question 3: Describe the result with outputs

### Add the outputs
```bash
cd /tmp/exam/terraform
cat > outputs.tf <<'EOF'
output "urls" {
  description = "Addresses of the public services"
  value = {
    for name, service in var.services : name => "http://${name}.example:${service.port}"
    if service.public
  }
}

output "ports" {
  description = "Ports of all services"
  value = [
    for port in sort([for p in distinct(values(var.services)[*].port) : format("%05d", p)]) : tonumber(port)
  ]
}
EOF
tofu init
tofu apply -auto-approve
```
- `{ for ... : key => value if condition }` makes a map, and `[ for ... : value ]` makes a list
- `distinct` keeps each port once
- `sort` only knows text, and as text, `10080` comes before `993`. `format("%05d", p)` adds zeros at the front, so that text and numbers have the same order. `tonumber` makes numbers again

### Check your work
```bash
cd /tmp/exam/terraform
tofu output urls
tofu output -json ports
```

### Good to know
- All `.tf` files of a folder belong together. Their names and their order do not matter.
- `tofu console` lets you try an expression before you use it.

## Question 4: Replace count with for_each

### Change the resources, and say what has moved
```bash
cd /tmp/exam/terraform
cat > main.tf <<'EOF'
variable "shops" {
  type    = list(string)
  default = ["rose", "tulip", "lily"]
}

resource "random_id" "token" {
  for_each    = toset(var.shops)
  byte_length = 8
}

resource "local_file" "shop" {
  for_each = toset(var.shops)
  filename = "${path.module}/shops/${each.key}.conf"
  content  = "token=${random_id.token[each.key].hex}\n"
}

moved {
  from = random_id.token[0]
  to   = random_id.token["rose"]
}
moved {
  from = random_id.token[1]
  to   = random_id.token["tulip"]
}
moved {
  from = random_id.token[2]
  to   = random_id.token["lily"]
}
moved {
  from = local_file.shop[0]
  to   = local_file.shop["rose"]
}
moved {
  from = local_file.shop[1]
  to   = local_file.shop["tulip"]
}
moved {
  from = local_file.shop[2]
  to   = local_file.shop["lily"]
}
EOF
tofu plan
```
The plan says `0 to add, 0 to change, 0 to destroy`, and lists six resources that have moved. Without the `moved` blocks, it would delete and create all of them.
```bash
cd /tmp/exam/terraform
tofu apply -auto-approve
```

### Close the shop
```bash
cd /tmp/exam/terraform
sed -i 's/"rose", "tulip", "lily"/"tulip", "lily"/' main.tf
tofu plan
tofu apply -auto-approve
grep . shops/*
```
Now the plan only deletes the two resources of `rose`.

### Good to know
- `tofu state mv 'random_id.token[1]' 'random_id.token["tulip"]'` does the same by hand, but only in your own state.
- Use `count` for things that are all the same, or for 0 or 1. Use `for_each` for everything that has a name.

## Question 5: Write a module

### The module
```bash
cd /tmp/exam/terraform
mkdir -p modules/site
cat > modules/site/main.tf <<'EOF'
variable "name" {
  type        = string
  description = "Name of the site"
}

variable "port" {
  type        = number
  description = "Port of the site"
  default     = 8080
}

resource "random_id" "this" {
  byte_length = 4
}

resource "local_file" "this" {
  filename = "${path.root}/sites/${var.name}.conf"
  content  = <<-EOT
    name=${var.name}
    port=${var.port}
    id=${random_id.this.hex}
  EOT
}

output "url" {
  description = "Address of the site"
  value       = "http://${var.name}.example:${var.port}"
}
EOF
```
- A variable without `default` must be given
- `path.root` is the folder of the project that uses the module, and `path.module` would be the folder of the module itself

### Use it twice
```bash
cd /tmp/exam/terraform
cat > main.tf <<'EOF'
module "flowers" {
  source = "./modules/site"
  name   = "flowers"
}

module "books" {
  source = "./modules/site"
  name   = "books"
  port   = 8090
}

output "urls" {
  value = [module.flowers.url, module.books.url]
}
EOF
tofu init
tofu apply -auto-approve
```
A new module needs `tofu init`, like a new provider.

### Check your work
```bash
cd /tmp/exam/terraform
grep . sites/*
tofu state list
```

### Good to know
- A module also works with `for_each`. Then one block is enough for any number of sites.

## Question 6: Rename resources without replacing them

### Change the names, and say what has moved
```bash
cd /tmp/exam/terraform
cat > main.tf <<'EOF'
resource "random_id" "api_key" {
  byte_length = 16
}

module "shop_config" {
  source  = "./modules/config-file"
  path    = "${path.root}/shop.conf"
  content = "api_key=${random_id.api_key.hex}\n"
}

moved {
  from = random_id.x
  to   = random_id.api_key
}

moved {
  from = local_file.file1
  to   = module.shop_config.local_file.this
}
EOF
tofu init
tofu plan
```
The plan has `0 to add, 0 to change, 0 to destroy`. Check this each time before you apply a new name: for OpenTofu, a resource with a new name is a new resource, and the old one is deleted.

### Apply it
```bash
cd /tmp/exam/terraform
tofu apply -auto-approve
tofu state list
```

### Good to know
- `tofu state mv` would only change your own state. Your colleagues would delete their key with the next apply. The `moved` blocks are part of the code, so they work for everybody.
- Delete the `moved` blocks only when every state has been updated.

## Question 7: Deal with manual changes

### See what is different
```bash
cd /tmp/exam/terraform
tofu plan
```
The plan wants to undo both changes. For `shop-cache`, this is right. For `shop-web`, the code is out of date.

### Put the right change into the code
```bash
cd /tmp/exam/terraform
sed -i '/"web"/,/^}/s/= 512/= 1024/' main.tf
tofu plan
```
Both containers are `updated in-place`, so they are not replaced.
```bash
cd /tmp/exam/terraform
tofu apply -auto-approve
```

### Check your work
```bash
cd /tmp/exam/terraform
tofu plan
docker inspect -f '{{.Name}} {{.HostConfig.CpuShares}} {{.HostConfig.RestartPolicy.Name}}' shop-web shop-cache
```

### Good to know
- `tofu plan -detailed-exitcode` ends with `2` if there is a difference. If a pipeline runs it every night, manual changes are noticed early.

## Question 8: Separate dev and prod

### Write the code
```bash
cd /tmp/exam/terraform
cat > main.tf <<'EOF'
locals {
  environments = {
    dev  = { servers = 1, size = "small" }
    prod = { servers = 3, size = "large" }
  }
  environment = lookup(local.environments, terraform.workspace, { servers = 0, size = "" })
}

resource "terraform_data" "workspace" {
  lifecycle {
    precondition {
      condition     = contains(keys(local.environments), terraform.workspace)
      error_message = "Select the workspace dev or prod."
    }
  }
}

resource "local_file" "server" {
  count    = local.environment.servers
  filename = "${path.module}/servers/${terraform.workspace}/server-${count.index + 1}.conf"
  content  = "size=${local.environment.size}\n"
}
EOF
tofu init
```
- `terraform.workspace` is the name of the selected workspace. It is also called so in OpenTofu
- If the condition of a `precondition` is not true, the plan stops with the message. `lookup` gives an empty environment for other workspaces, so that this message appears and not another one before it

### Apply both
```bash
cd /tmp/exam/terraform
tofu workspace new dev
tofu apply -auto-approve
tofu workspace new prod
tofu apply -auto-approve
```

### Check your work
```bash
cd /tmp/exam/terraform
grep . servers/*/*
tofu workspace select default
tofu plan
```
The last command stops with the message.

### Good to know
- Each workspace has its own state, in the folder `terraform.tfstate.d`. But they share the code and the access rights. If nobody in dev may touch prod, use separate folders with separate states and accounts.

## Question 9: Take over a running container

### Look at the container
```bash
docker inspect shop-db | less -FX
docker inspect -f '{{.Id}}' shop-db
```

### Describe it and take it over
```bash
cd /tmp/exam/terraform
cat > database.tf <<EOF
import {
  to = docker_container.db
  id = "$(docker inspect -f '{{.Id}}' shop-db)"
}

resource "docker_container" "db" {
  name       = "shop-db"
  image      = "practice-server"
  command    = ["sh", "-c", "sleep infinity"]
  init       = true
  cpu_shares = 512
  restart    = "unless-stopped"
  env        = ["DB_NAME=shop"]

  ports {
    internal = 5432
    external = 5433
    ip       = "127.0.0.1"
  }

  lifecycle {
    # The provider cannot read them, and would replace the container
    ignore_changes = [env, ports]
  }
}
EOF
tofu init
tofu plan
```
The plan must say `1 to import, 0 to add` and `0 to destroy`. Without `ignore_changes`, it says `forces replacement`: the provider does not know the environment variables and the ports, believes that they are missing, and wants to create a new container. All orders would be gone.
```bash
cd /tmp/exam/terraform
tofu apply -auto-approve
```

### Change the CPU share
```bash
cd /tmp/exam/terraform
sed -i 's/cpu_shares = 512/cpu_shares = 1024/' database.tf
tofu plan
tofu apply -auto-approve
```
Here, the container is `updated in-place`.

### Check your work
```bash
cd /tmp/exam/terraform
tofu plan
docker exec shop-db cat /data/orders.txt
```

### Good to know
- `tofu import docker_container.db ID` is the older way. It changes the state at once, without a plan that you could read first.
- `lifecycle { prevent_destroy = true }` stops every plan that would delete this resource. For a database, this is a good idea.
- If the container must be replaced one day, the ignored values are used for the new one. This is why it is good to have them in the code.

## Question 10: Keep the state in Kubernetes

### Describe where the state is
```bash
cd /tmp/exam/terraform
cat > backend.tf <<'EOF'
terraform {
  backend "kubernetes" {
    namespace     = "tofu-state"
    secret_suffix = "shop"
    config_path   = "/home/candidate/.kube/kubeconfig"
  }
}
EOF
```
The name of the Secret is made of `tfstate`, the name of the workspace, and `secret_suffix`.

### Move the state
```bash
cd /tmp/exam/terraform
tofu init -migrate-state -force-copy
```
`-force-copy` answers the question if the state should be copied with yes.

### Check it, and then delete the local copies
```bash
cd /tmp/exam/terraform
kubectl get secret -n tofu-state
tofu state list
tofu plan
rm -f terraform.tfstate terraform.tfstate.backup
```

### Good to know
- While somebody applies a change, a Lease in the same namespace locks the state. A second apply at the same time stops with an error.
- A Secret can have about 1 MB. Large projects use an object store or a database.
- Everybody who may read Secrets in this namespace can read the state.

## Question 11: Write tests

### Write the file
```bash
cd /tmp/exam/terraform
mkdir -p tests
cat > tests/web.tftest.hcl <<'EOF'
mock_provider "docker" {}

run "prod" {
  command = plan

  variables {
    environment = "prod"
  }

  assert {
    condition     = docker_container.web.name == "web-prod"
    error_message = "The name in prod is wrong"
  }
  assert {
    condition     = docker_container.web.memory == 512
    error_message = "The memory in prod is wrong"
  }
  assert {
    condition     = docker_container.web.restart == "always"
    error_message = "The restart policy in prod is wrong"
  }
}

run "dev" {
  command = plan

  variables {
    environment = "dev"
  }

  assert {
    condition     = docker_container.web.name == "web-dev"
    error_message = "The name in dev is wrong"
  }
  assert {
    condition     = docker_container.web.memory == 128
    error_message = "The memory in dev is wrong"
  }
  assert {
    condition     = docker_container.web.restart == "no"
    error_message = "The restart policy in dev is wrong"
  }
}

run "other_environments_are_refused" {
  command = plan

  variables {
    environment = "test"
  }

  expect_failures = [var.environment]
}
EOF
```
- `mock_provider` replaces the provider. It knows all resources and arguments, but it does nothing
- `expect_failures` turns the result around: this test only passes if the rule of the variable refuses the value

### Run the tests
```bash
cd /tmp/exam/terraform
DOCKER_HOST=unix:///nowhere.sock tofu test
```

### Check that they find mistakes
```bash
cd /tmp/exam/terraform
cp main.tf /tmp/main.tf.good
sed -i 's/512 : 128/256 : 128/' main.tf
tofu test
cp /tmp/main.tf.good main.tf
tofu test
```
The first run fails and names the broken rule.

### Good to know
- `command = apply` really creates the resources and deletes them after the test. With a mock, this is only needed for values that are unknown before the apply.

## Question 12: Encrypt the state

### Describe the encryption
```bash
cd /tmp/exam/terraform
cat > encryption.tf <<'EOF'
variable "passphrase" {
  type        = string
  description = "Passphrase for the state, at least 16 characters"
  sensitive   = true
}

terraform {
  encryption {
    key_provider "pbkdf2" "passphrase" {
      passphrase = var.passphrase
    }
    method "aes_gcm" "encrypted" {
      keys = key_provider.pbkdf2.passphrase
    }
    method "unencrypted" "before" {}

    state {
      method = method.aes_gcm.encrypted
      fallback {
        method = method.unencrypted.before
      }
    }
    plan {
      method = method.aes_gcm.encrypted
    }
  }
}
EOF
```
- `pbkdf2` makes a key from the passphrase, and `aes_gcm` encrypts with this key
- `fallback` is needed once: the state is still readable text, and OpenTofu would refuse to open it

### Write the state again
```bash
cd /tmp/exam/terraform
export TF_VAR_passphrase="$(cat /tmp/exam/passphrase)"
tofu init
tofu apply -auto-approve
head -c 300 terraform.tfstate
```

### Remove the fallback and the old copies
```bash
cd /tmp/exam/terraform
export TF_VAR_passphrase="$(cat /tmp/exam/passphrase)"
python3 - <<'EOF'
import re
text = open("encryption.tf").read()
text = re.sub(r'    method "unencrypted" "before" \{\}\n', '', text)
text = re.sub(r'      fallback \{.*?\n      \}\n', '', text, flags=re.S)
open("encryption.tf", "w").write(text)
EOF
rm -f terraform.tfstate.backup release.tfplan
tofu plan
ls -la
```
`terraform.tfstate.backup` is the state before the last change, in plain text. A plan file is a ZIP file with a copy of the state, so the password is in `release.tfplan` too.

### Good to know
- If the passphrase is lost, the state is lost. Keep it in a password manager, or use a key service of your cloud provider instead of `pbkdf2`.
- If others could read the old files, for example in Git, change the password of the database too.
