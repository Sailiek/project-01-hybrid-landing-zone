# Automated Hybrid Landing Zone

A security-focused, on-premises infrastructure foundation applying
cloud landing zone principles through Proxmox VE, OPNsense,
Terraform, Cloud-init and Ansible.

**Release:** v1.0.0 MVP

## Architecture

```mermaid
flowchart TD
    MINT["Linux Mint — Administration"]
    PVE["Proxmox VE"]
    FW["OPNsense Firewall"]
    S["VLAN 20 — SERVICES"]
    T["VLAN 30 — TESTS"]
    A["VLAN 40 — ADMIN reserved"]
    VM1["Debian VM 140"]
    VM2["Debian VM 150"]

    MINT --- PVE
    PVE --- FW
    FW --- S
    FW --- T
    FW --- A
    S --- VM1
    T --- VM2
```

- [Detailed network and security architecture](diagrams/network-architecture.md)
- [Infrastructure automation workflow](diagrams/automation-workflow.md)

## Engineering objectives

- Network segmentation and least-privilege administration.
- Declarative infrastructure provisioning.
- Reusable configuration management and workload hardening.
- Controlled infrastructure lifecycle and change recovery.
- Evidence-based security and connectivity validation.

## Technology stack

| Technology | Responsibility |
|---|---|
| Proxmox VE | Virtualization and guest lifecycle |
| OPNsense | Routing, segmentation and network firewall |
| Terraform | Workload provisioning and firewall alias management |
| Cloud-init | Initial guest identity, SSH and network configuration |
| Ansible | Debian baseline and security hardening |
| nftables | Host-level network protection |
| auditd | Security configuration auditing |
| Git | Version control and infrastructure documentation |

## Implemented capabilities

- VLAN-aware virtual networking and independent management access.
- Two Terraform-managed Debian workloads across separate VLANs.
- Dedicated API identities and TLS-verified provider connections.
- Dynamic firewall alias membership and Ansible inventory generation.
- Public-key SSH authentication and restrictive host firewall policies.
- Targeted audit rules and centralized NTP synchronization.
- Graceful guest shutdown and private configuration recovery artifacts.

## Validation results

| Scenario | Observed result |
|---|---|
| Multi-workload Terraform provisioning | PASS |
| Terraform convergence | No changes |
| Workload rebuild and reconfiguration | PASS |
| SSH administration from trusted workstation | PASS |
| Inter-VLAN SSH isolation | PASS |
| Intra-VLAN workload SSH protection | PASS |
| Security configuration persistence after guest restart | PASS |
| Ansible idempotence | 15 tasks, zero changes per workload |
| Configuration backup integrity | 10 files verified with SHA-256 |
| Graceful guest shutdown | PASS |
| Secure physical hypervisor poweroff | PASS |

These are documented manual validation results, not an exhaustive
automated test suite or production security certification.

See the [complete validation record](tests/network-validation.md).

## Cloud architecture mapping

The implementation is local, but its engineering principles are
transferable to public cloud environments.

| Homelab concept | Microsoft Azure | AWS |
|---|---|---|
| Network segmentation | VNet and subnets | VPC and subnets |
| Routing and network filtering | Route tables, NSGs, Azure Firewall | Route tables, security groups, Network Firewall |
| Debian workloads | Azure Virtual Machines | EC2 instances |
| Dedicated automation identities | Microsoft Entra service principals | IAM roles |
| Declarative provisioning | Terraform | Terraform |
| Guest configuration | Cloud-init and Ansible | Cloud-init and Ansible |

These are conceptual correspondences rather than exact component
equivalences. No public cloud resources are deployed by this project.

## Release scope

The MVP delivers a single physical hypervisor with a manually
prepared network foundation and automated workload provisioning
and hardening.

PVE-02, a DMZ, a dedicated bastion, complete application architecture,
automated infrastructure bootstrap, exhaustive IPv6 validation and
full disaster recovery remain outside the delivered scope.

## Documentation

- [Architecture and design decisions](docs/architecture.md)
- [Network architecture](docs/network.md)
- [Security policy](docs/security.md)
- [Deployment and recovery](docs/deployment.md)
- [Infrastructure automation](docs/automation.md)
- [ADR-001 — Hypervisor topology](docs/decisions/ADR-001-hypervisor-topology.md)
- [ADR-002 — Network security and lifecycle](docs/decisions/ADR-002-network-security.md)
- [Validation evidence](tests/network-validation.md)
- [Historical target requirements](docs/CDC-P1.md)

Secrets, private keys, Terraform state and private recovery artifacts
are maintained outside version control.

## Portfolio

Project 01 of the [Homelab Portfolio](https://github.com/Sailiek/homelab-portfolio),
providing a foundation for future DevSecOps and detection engineering projects.
