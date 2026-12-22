# OpenTofu & Terraform CLI Reference (+ Terragrunt & tflint)
# OpenTofu (MPL-2.0 OSS drop-in): https://opentofu.org/docs/cli/
# Terraform CLI docs:             https://developer.hashicorp.com/terraform/cli
#
# Runnable local KVM/libvirt & local K8s lab stacks live in the sibling repo:
#   https://github.com/krasnosvar/5_devops_sre_knowledgebase/tree/main/0_lab_setup/06_turnkey_stands
#
# Quick one-command local stand launch (assuming sibling checkout `../5_devops_sre_knowledgebase`):
#   STANDS="../5_devops_sre_knowledgebase/0_lab_setup/06_turnkey_stands"
#   tofu -chdir="$STANDS/01_kind_platform" init && tofu -chdir="$STANDS/01_kind_platform" apply
#   tofu -chdir="$STANDS/02_kvm_k3s_cluster" init && tofu -chdir="$STANDS/02_kvm_k3s_cluster" apply
#   tofu -chdir="$STANDS/03_kvm_standalone_vms" init && tofu -chdir="$STANDS/03_kvm_standalone_vms" apply
#   tofu -chdir="$STANDS/04_sre_incident_lab" init && tofu -chdir="$STANDS/04_sre_incident_lab" apply -var="scenario=pending_pods"

# --- Core workflow (replace `tofu` with `terraform` where needed) ---
tofu init                               # download providers + modules
tofu init -upgrade                      # upgrade providers within constraints
tofu init -migrate-state                # migrate backend (e.g. local -> S3)
tofu init -reconfigure                  # re-init ignoring existing state

tofu fmt -recursive                     # canonical HCL formatting
tofu fmt -check -recursive              # CI check (exits 1 if unformatted)
tofu validate                           # validate HCL syntax and types
tofu test                               # run native `.tftest.hcl` module tests

tofu plan -out=tfplan                   # save deterministic plan file
tofu plan -refresh-only                 # check real-world drift without edits
tofu plan -var="vm_count=3" -var-file=lab.tfvars

tofu apply tfplan                       # apply reviewed plan file
tofu apply -auto-approve                # non-interactive apply (CI / local lab)
tofu apply -replace=libvirt_domain.node[0]  # recreate specific resource

tofu destroy                            # tear down all managed resources
tofu -chdir=envs/dev apply              # run in target directory without cd

# --- Inspect & outputs ---
tofu show
tofu show -json tfplan | jq .
tofu output
tofu output -json
tofu output -raw kubeconfig_path
tofu providers
tofu graph | dot -Tsvg > graph.svg

# --- State surgery ---
tofu state list
tofu state list 'module.vpc.*'
tofu state show aws_instance.web
tofu state pull > state.backup.json
tofu state mv aws_instance.old aws_instance.new
tofu state rm aws_instance.unmanaged    # stop tracking without destroying

# Check how many resources a saved plan will destroy/recreate:
tofu show -json tfplan \
  | jq '[.resource_changes[] | select(.change.actions[] == "delete")] | length'

# Declarative import block (OpenTofu / Terraform >= 1.5, previewed in plan):
# import {
#   to = aws_s3_bucket.logs
#   id = "prod-audit-logs"
# }
# tofu plan -generate-config-out=generated.tf

# --- OpenTofu native client-side state & plan encryption (>= 1.7) ---
# Encrypts tfstate at rest (local or S3) before it leaves the workstation:
# terraform {
#   encryption {
#     key_provider "pbkdf2" "passphrase" {
#       passphrase = var.state_passphrase
#     }
#     method "aes_gcm" "default" {
#       keys = key_provider.pbkdf2.passphrase
#     }
#     state { method = method.aes_gcm.default }
#     plan  { method = method.aes_gcm.default }
#   }
# }

# --- Workspaces & partial backend config ---
tofu workspace list
tofu workspace new staging
tofu workspace select default
tofu init -backend-config=backend.hcl   # keep backend credentials out of git
tofu force-unlock LOCK_ID

# --- Terragrunt (multi-env orchestration) & tflint ---
tflint --init
tflint --recursive

terragrunt run-all plan
terragrunt run-all apply --terragrunt-non-interactive
terragrunt graph-dependencies

# --- Troubleshooting ---
TF_LOG=INFO tofu apply 2>&1 | tee apply.log
