
# Infrastructure Automation

## Overview

Validated on 19 December 2026.

The automation workflow provisions a Debian workload from an existing
Proxmox template, manages its OPNsense firewall access, exports an
Ansible inventory and applies a reusable baseline role.

## Validated toolchain

| Component | Version |
|---|---|
| Proxmox VE | 9.2.4 |
| OPNsense | 26.7.4_1 |
| Terraform | 1.17.3 |
| bpg/proxmox | 0.125.2 |
| browningluke/opnsense | 0.26.0 |
| Ansible Core | 2.21.7 |

## Prerequisites

- Operational Proxmox and OPNsense infrastructure.
- Debian Cloud-init template with QEMU Guest Agent.
- Dedicated Proxmox resource pool.
- Working management routes and API connectivity.
- Restricted API identities for both providers.
- Trusted TLS certificates and verified SSH host keys.
- Dedicated workload SSH key pair.

API credentials are injected through environment variables:

- PROXMOX_VE_API_TOKEN
- OPNSENSE_API_KEY
- OPNSENSE_API_SECRET

SSL_CERT_FILE points to a trusted local certificate bundle.

Secrets, private keys, state and saved plans must not be committed.

## Deployment workflow

1. Copy terraform.tfvars.example to terraform.tfvars.
2. Adjust the environment-specific values.
3. Load the API credentials.
4. Initialize and validate Terraform.
5. Import the existing LAB_WORKLOADS alias if not already managed.
6. Review and apply the Terraform plan.
7. Wait for Cloud-init to complete and verify the SSH host key.
8. Export the Ansible inventory.
9. Execute the Ansible baseline playbook.

The existing firewall alias must be imported using its actual UUID.
It must not be created again or destroyed.

## Terraform

The Proxmox provider manages the workload lifecycle.
The OPNsense provider manages the existing LAB_WORKLOADS alias.

Configuration includes:

- Linked cloning from the Debian template.
- CPU and memory allocation.
- VLAN assignment.
- Static IPv4 addressing.
- Cloud-init user and SSH public key configuration.
- Protected firewall alias management.
- Ansible inventory output.

A local state backend is currently used.

## Ansible

The baseline role validates the operating system, installs required
packages and enables auditd.

Generate the inventory:

```bash
terraform -chdir=terraform output -json ansible_inventory \
  > ansible/inventory.generated.json
```

Install the Python dependencies in a dedicated virtual environment
using ansible/requirements.txt.

Run the playbook:

```bash
ansible-playbook \
  -i ansible/inventory.generated.json \
  --private-key ~/.ssh/keys/homelab_workloads_ed25519 \
  ansible/site.yml
```

## Validation results

| Test | Result |
|---|---|
| TLS and API authentication | PASS |
| Scoped Proxmox permissions | PASS |
| Terraform VM creation | PASS |
| Terraform VM startup | PASS |
| Cloud-init configuration | PASS |
| Existing firewall alias import | PASS |
| Automated firewall alias update | PASS |
| SSH connectivity and host key verification | PASS |
| Terraform idempotence | PASS |
| Terraform VM replacement | PASS |
| SSH host key regeneration after replacement | PASS |
| Ansible inventory generation | PASS |
| Ansible baseline configuration | PASS |
| Ansible idempotence (changed=0) | PASS |
| Ansible reconfiguration after VM replacement | PASS |

The VM replacement operation completed in approximately 33 seconds.
Cloud-init completed in approximately 185 seconds, including package
upgrades.

## Security and limitations

Both API connections use TLS verification.

Proxmox write permissions are scoped to the managed resource pool,
required template, storage and network resources. Read access is
available across the hypervisor.

The OPNsense identity has alias management privileges, not full
administrator access.

The existing shared firewall alias is protected using prevent_destroy.

Targeted VM replacement does not remove its IP from the shared alias.

The initial template, firewall configuration, API identities and trust
configuration remain bootstrap dependencies.

Remote state, centralized secret management, automated template
maintenance and comprehensive automated testing remain future work.

This workflow has been validated on one Terraform-managed Debian VM.
