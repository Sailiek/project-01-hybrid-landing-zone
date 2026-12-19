# Automated Hybrid Landing Zone

A security-focused homelab foundation combining Proxmox VE,
OPNsense, Terraform, Cloud-init and Ansible.

## Objectives

- Segmented networking and least-privilege administration
- Reproducible infrastructure and controlled change recovery
- Infrastructure as Code and automated configuration
- Evidence-based security and connectivity validation

## Current implementation

- Physical Proxmox hypervisor, VLAN-aware networking and
  OPNsense routing and firewall.
- Restricted host management and controlled network connectivity.
- Local modular network lifecycle with idempotent start/stop.
- Declarative multi-workload Debian VM provisioning from an existing template.
- Automated OPNsense firewall alias management.
- TLS-verified API access with dedicated, restricted identities.
- Ansible inventory exported from Terraform outputs.
- Automated Debian baseline and workload hardening, including SSH, nftables, auditd rules and centralized NTP.
- Validated VM destruction, recreation and reconfiguration.

## Automation workflow

Terraform provisions multiple workloads and automatically manages their firewall access.
Cloud-init configures networking and SSH access.
Ansible consumes the generated inventory and applies a reusable
system configuration role.

## Documentation

- [Architecture](docs/architecture.md)
- [Network](docs/network.md)
- [Security](docs/security.md)
- [Manual deployment and recovery](docs/deployment.md)
- [Infrastructure automation](docs/automation.md)
- [ADR-001 — Hypervisor topology](docs/decisions/ADR-001-hypervisor-topology.md)
- [ADR-002 — Network security and lifecycle](docs/decisions/ADR-002-network-security.md)
- [Network validation](tests/network-validation.md)

## Project status

The PVE-01 network foundation and the first end-to-end automation
workflow have been implemented and validated.

Terraform provisioning, firewall management and Ansible configuration
were tested successfully on a Debian workload, including a complete
rebuild and repeated idempotence checks.

The second hypervisor, full infrastructure bootstrap and automated
validation suite remain planned.

Secrets, Terraform state and machine-specific configurations
are kept outside public version control.

## Portfolio

Part of the [Homelab Portfolio](https://github.com/Sailiek/homelab-portfolio).
