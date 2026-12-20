
# Infrastructure Automation

## Overview

Validated on 19 December 2026.

The automation workflow provisions multiple Debian workloads from an
existing Proxmox template, manages their OPNsense firewall access,
generates a grouped Ansible inventory and applies reusable baseline and hardening roles.

The multi-workload implementation was validated during S06.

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

### Debian template requirements

The source template must provide:

- Debian with Cloud-init and a functional QEMU Guest Agent.
- Python 3 available at `/usr/bin/python3`.
- OpenSSH server with a functional public-key authentication configuration.
- A Cloud-init administration user with working sudo privileges.
- An unattended privilege escalation configuration for the current automation workflow.
- Systemd and the `systemd-timesyncd` package.

The NTP service is configured by the hardening role but its package
is currently a template prerequisite.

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
9. Review the Ansible administration address and template prerequisites.
10. Apply the baseline and hardening roles using the safe deployment procedure below.

The existing firewall alias must be imported using its actual UUID.
It must not be created again or destroyed.

## Terraform

The Proxmox provider manages workload lifecycles using a map of objects
and `for_each`. Each workload has a stable logical identifier.

Adding a workload requires updating the workload map, rather than
duplicating resource definitions. The same configuration drives VM
provisioning, firewall alias membership and Ansible inventory generation.

Variable validation enforces unique managed VM IDs and IPv4 addresses,
and restricts workloads to VLANs 20 and 30.

These checks do not detect conflicts with resources outside Terraform.

The original VM was migrated to its new resource address using a
`moved` block, without recreating or modifying the physical VM.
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

## Managed workloads

| Workload | VMID | VLAN | IPv4 address | Ansible group |
|---|---:|---:|---|---|
| services-01 | 140 | 20 | 192.168.20.140/24 | services |
| tests-01 | 150 | 30 | 192.168.30.150/24 | tests |

Both workloads use one vCPU and 1024 MiB of RAM.

## Ansible

The generated inventory groups workloads according to their declared
Ansible group. The shared baseline targets all hosts in this dedicated
inventory.

The baseline role validates the operating system, installs required
packages and enables auditd.

Generate the inventory:

```bash
terraform -chdir=terraform output -json ansible_inventory \
  > ansible/inventory.generated.json
```

Install the Python dependencies in a dedicated virtual environment
using ansible/requirements.txt.

### Safe first deployment

Before applying hardening in a new environment:

1. Verify the administration source IPv4 address as observed by the workload.
2. Adapt `hardening_admin_ipv4` in `ansible/group_vars/all.yml`.
3. Confirm SSH authentication and sudo privileges.
4. Ensure an independent recovery path, such as the Proxmox console.
5. Preserve the known-good firewall configuration and prepare a timed rollback
   before applying firewall changes.
6. Apply the playbook to one canary workload first using `--limit services`
   in the current inventory.
7. Verify the active firewall rules and establish a new SSH connection
   before cancelling the rollback.
8. Apply the configuration to the remaining workloads.

An existing SSH connection may survive a firewall misconfiguration
because established connections are permitted. A fresh SSH connection
is therefore required to validate continued administrative access.

The timed rollback is an explicit operational safeguard and is not
automatically scheduled by the Ansible role.

After successful canary validation, run the full playbook:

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

During S05, the VM replacement operation completed in approximately 33 seconds.
Cloud-init completed in approximately 185 seconds, including package
upgrades.

## Multi-workload validation (S06)

| Test | Result |
|---|---|
| Terraform state address migration | PASS |
| Migration without VM recreation | PASS |
| Second workload provisioning | PASS |
| Dynamic firewall alias extension | PASS |
| Preservation of existing alias entries | PASS |
| Dynamic Ansible inventory grouping | PASS |
| SSH host key verification | PASS |
| Baseline configuration on both workloads | PASS |
| Second Ansible execution (changed=0) | PASS |
| auditd active on both workloads | PASS |
| DNS resolution and IPv4 HTTPS connectivity | PASS |
| Inter-VLAN SSH isolation in both directions | PASS |
| Management API isolation from both workloads | PASS |
| Terraform convergence after deployment | PASS |

The second workload was provisioned in approximately 29 seconds.
The reviewed deployment plan contained one creation, one modification
and no destruction.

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

The workflow has been validated on two Terraform-managed Debian VMs
across distinct VLANs on a single Proxmox hypervisor.

A local Fish helper can load API credentials into the Terraform process
without keeping them in the global shell environment. The helper and
credentials are maintained outside this repository. Local credential
files must have restrictive permissions; they are not an encrypted vault.

The network validation covers the tested IPv4 flows. Comprehensive
IPv6 testing, automated regression testing and multi-hypervisor
deployment remain outside the current validation scope.

## S07 — Reusable hardening role

The hardening role extends the Debian baseline with:

- Validated SSH configuration and conditional service reload.
- Templated nftables policy with configurable administration address.
- Persistent and targeted auditd rules.
- Gateway-based NTP configuration.

The initial SSH and firewall deployments were tested on the SERVICES
workload before being applied to the TESTS workload.

Handlers apply configuration changes only when the corresponding
managed files change.

A subsequent full Ansible execution completed with zero changes
and zero failures on both managed workloads.

## S08 — Infrastructure lifecycle and validation

The Proxmox API requires Sys.Modify at / to configure VM startup
and shutdown ordering. This broad privilege is deliberately not
granted to the Terraform automation identity.

Startup ordering is managed by the Proxmox administrator.
Terraform excludes the startup attribute through ignore_changes.
The administrator must reapply these settings after VM recreation.

Terraform credentials are loaded through the local homelab-tf
wrapper. Credentials remain outside the repository.

After a complete guest shutdown and restart, Terraform reported
no changes. Both Ansible workloads completed 15 tasks with zero
changes, failures or unreachable hosts, validating idempotence.

The dedicated workload SSH key must be explicitly selected when
running Ansible from a new terminal session.
