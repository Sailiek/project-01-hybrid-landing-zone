# Automated Hybrid Landing Zone

A security-focused homelab foundation based on Proxmox VE, OPNsense and Cloud-init, progressively moving toward Terraform and Ansible automation.

## Objectives

- Segmented networking and least-privilege administration
- Reproducible infrastructure and controlled change recovery
- Infrastructure as Code and automated configuration
- Evidence-based security and connectivity validation

## Current implementation

- Physical Proxmox hypervisor, VLAN-aware bridge, OPNsense routing and firewall, two Debian validation workloads.
- Restricted host management, independent workstation input and forwarding policies, controlled outbound connectivity.
- Local modular network lifecycle: on-demand routes/NAT, default isolation at boot, idempotent start/stop and tested conflict recovery.
- Timed firewall recovery and host restart validation, with representative positive and negative network tests.

## Documentation

- [Architecture](docs/architecture.md)
- [Network](docs/network.md)
- [Security](docs/security.md)
- [Manual deployment and recovery](docs/deployment.md)
- [ADR-001 — Hypervisor topology](docs/decisions/ADR-001-hypervisor-topology.md)
- [ADR-002 — Network security and lifecycle](docs/decisions/ADR-002-network-security.md)
- [Network validation](tests/network-validation.md)

## Project status

PVE-01 network foundation implemented and manually validated (S04, 3 December 2026). Terraform, Ansible, PVE-02 and automated test suite are planned, not delivered. Local machine-specific scripts and raw configurations are private; this repository currently documents the design, operational workflow and observed results, not a turnkey deployment. See the validation record for coverage and remaining limitations.

## Portfolio

Part of the [Homelab Portfolio](https://github.com/Sailiek/homelab-portfolio).
