# Network Architecture — Automated Hybrid Landing Zone

**Project:** P1 — Automated Hybrid Landing Zone
**Architecture baseline:** S02 design, updated by S03–S04 implementation.

Status: manually implemented in S03 (28 November 2026), hardened and lifecycle-tested in S04 (3 December 2026). This is a network foundation, not a completed automated landing zone. Terraform and Ansible automation has been validated for two managed workloads across VLANs 20 and 30 (S06, 19 December 2026). The second hypervisor, DMZ and production-grade management isolation are not yet delivered.

## 1. Purpose and scope

This document defines addressing, segmentation, routing and connectivity requirements, distinguishing implemented infrastructure from future design. Related documents: [architecture overview](architecture.md), [security policy](security.md), [deployment](deployment.md) and [ADR-001 — Hypervisor topology](decisions/ADR-001-hypervisor-topology.md).

## 2. Implemented topology

```mermaid
flowchart TD
  Internet((Internet)) --- WiFi[Wi-Fi uplink]
  WiFi --- Mint[Linux Mint: NAT + administration]
  Mint --- B0[vmbr0 — 192.168.137.0/24]
  B0 --- PVE[Proxmox management .10]
  B0 --- FW[OPNsense WAN .20]
  FW ---|802.1Q trunk 20/30/40| B1[vmbr1 VLAN-aware]
  B1 ---|access 20| S[Services .20.10]
  B1 ---|access 30| T[Tests .30.10]
  B1 ---|VLAN 40| A[Admin reserved — no workload]
```

Mint Ethernet: `192.168.137.1/24`; Proxmox: `192.168.137.10/24`, gateway Mint; OPNsense WAN: `192.168.137.20/24`, gateway Mint. The physical link between Mint and PVE carries the management/WAN segment. `vmbr1` is an internal software bridge, with no physical port or host IPv4 address. The management segment is shared with the firewall WAN; it is not an isolated management VLAN.

| Zone | VLAN | Subnet | Gateway | Test workload |
|---|---:|---|---|---|
| SERVICES | 20 | 192.168.20.0/24 | 192.168.20.1 | VM 120, .10 |
| TESTS | 30 | 192.168.30.0/24 | 192.168.30.1 | VM 130, .10 |
| ADMIN | 40 | 192.168.40.0/24 | 192.168.40.1 | Reserved, untested |

### Physical interfaces and bridges

| Device | Interface | Address / attachment | Role |
|---|---|---|---|
| Linux Mint | `enp0s31f6` | `192.168.137.1/24` | Ethernet gateway |
| Linux Mint | `wlp0s20f3` | Dynamic | Internet uplink |
| PVE-01 | `vmbr0` | `nic0`, `192.168.137.10/24` | Management and WAN transport |
| PVE-01 | `vmbr1` | No physical port, no host IPv4 | Internal VLAN transport |

The ZBook and PVE-01 are connected directly by Ethernet. Mint provides upstream routing and NAT through a manually invoked local lifecycle orchestrator; the `lanshare` component manages NAT and compatibility forwarding rules. The external Wi-Fi address and subnet are deliberately excluded from the project addressing plan.

## 3. Segmentation decisions

The S03 VLAN allocation replaces the S02 initial addressing proposal for the current implementation. The former proposal is retained below for historical traceability only; it is not an active or approved future allocation.

| Former VLAN | Former zone | Former subnet | Former gateway |
|---|---|---|---|
| 10 | DMZ | 10.10.10.0/24 | 10.10.10.1 |
| 20 | ADMIN | 10.10.20.0/24 | 10.10.20.1 |
| 30 | APP | 10.10.30.0/24 | 10.10.30.1 |
| 99 | MANAGEMENT | 10.10.99.0/24 | 10.10.99.1 |

Future DMZ, application and management requirements remain in scope for design review; their final VLAN IDs and subnets must be reconciled with S03 before deployment. Physical PVE management remains outside the internal VLANs. ADMIN VLAN 40 is reserved and has no test workload.

- Assign workloads to zones according to function and trust requirements.
- Route and filter inter-VLAN flows through OPNsense.
- Same-VLAN traffic can be switched locally without traversing OPNsense; host or hypervisor controls may be required.
- Explicitly authorize connectivity according to service requirements.
- Preserve PVE-01 management access independently of OPNsense.
- No physical managed switch is required for the initial virtual segmentation; extending L2 VLANs to PVE-02 is not planned initially.

## 4. Hypervisor configuration

Relevant `/etc/network/interfaces` stanza:

```text
auto vmbr1
iface vmbr1 inet manual
    bridge-ports none
    bridge-stp off
    bridge-fd 0
    bridge-vlan-aware yes
    bridge-vids 20 30 40
```

OPNsense VM 101 has two VirtIO NICs: `net0` on `vmbr0` (WAN), `net1` on `vmbr1` (trunk `20;30;40`). The trunk still has an untagged PVID 1; the parent `vtnet1` has no IPv4/IPv6 configuration, and the old LAN allow rule and anti-lockout rule are disabled. Removing residual untagged transport is pending.

OPNsense interfaces `vlan0.20`, `vlan0.30`, `vlan0.40` share parent `vtnet1`, use 802.1Q and static IPv4, with no upstream gateway. The WAN has the only default gateway. Each Debian VM uses an access port (tag 20 or 30), not a guest-side trunk.

## 5. Routing, NAT and DNS

Mint uses explicit routes to each internal /24 via 192.168.137.20. Workloads use their respective VLAN gateway. OPNsense automatic outbound NAT translates VLAN traffic to its WAN IP, and Mint masquerades the WAN subnet through the Wi-Fi uplink. This double NAT is a lab constraint. Administration uses routing and restrictive rules, not port forwarding.

Unbound listens on port 53; both workloads resolve names through their local gateway. DNSSEC is enabled in the UI; validation of DNSSEC behavior and ACL hardening are pending. Dnsmasq also listens on 53053; dependency review is pending. The old DHCP range was identified; its removal was not independently confirmed. NTP synchronization is currently blocked for workloads and needs a central time service configuration.

Mint routes are deliberately runtime-only: the local orchestrator recreates them on demand via OPNsense WAN and removes them on stop. IPv4 forwarding and restrictive boot-time guard configuration persist; NAT and lab routes do not. Double start/stop and a route-conflict rollback were tested. The packet path for outbound traffic is workload → VLAN → OPNsense → WAN/management subnet → Mint → Wi-Fi → Internet. Double NAT is acceptable for the initial outbound-only lab but complicates inbound access and troubleshooting. Internet access must not imply unrestricted access to management services. PVE-02 outbound routing and filtering remain to be designed.

## 6. PVE-02 Networking — Planned

PVE-02 will run as a nested Proxmox VE virtual machine under KVM/QEMU on Linux Mint.

Its networking will separate:

- Hypervisor management.
- Laboratory workloads.
- Authorized upstream connectivity.

The existing libvirt `default` network uses `192.168.122.0/24`, but it is not yet approved as the final PVE-02 management network.

A candidate workload network is:

| Parameter | Proposed value |
|---|---|
| Network | `10.20.30.0/24` |
| Role | PVE-02 application workloads |
| Gateway | To be defined |
| Routing | Controlled Layer 3 interconnection |
| Status | Candidate — not implemented |

The final design must define the exact routing path between PVE-01 and PVE-02 without exposing the Mint host to untrusted workload traffic.

### Interconnection requirements

- Avoid extending Layer 2 VLANs between hypervisors in the initial implementation.
- Prevent unrestricted workload access to the Mint host.
- Allow only explicitly authorized inter-network flows.
- Preserve administration of both hypervisors.
- Ensure workload Internet access is controlled.
- Document any required NAT or static routes.

## 7. Traffic policy

### OPNsense IPv4 policy (S03, regression-tested in S04)

| Source | Destination | Policy / status |
|---|---|---|
| Mint | OPNsense WAN | SSH and HTTPS permitted |
| Mint | Two managed Debian IPs | SSH permitted |
| SERVICES / TESTS | Own gateway | ICMP echo and TCP/UDP DNS permitted |
| SERVICES / TESTS | Other firewall addresses, private and selected non-public networks | Blocked by configured policy; representative flows tested |
| SERVICES / TESTS | Other VLAN | Denied by default; both directions tested |
| SERVICES / TESTS | Destinations outside non-public alias | TCP 80/443 permitted; web access tested |
| ADMIN | Other networks | No explicit allow policy; workload validation pending |
| Unsolicited inbound | Internal workloads | Deny by default; no comprehensive external test claimed |

Stateful replies to authorized connections are allowed. See [security.md](security.md) for rule details and test evidence. S04 added independent Mint input/forwarding controls and re-enabled the PVE host firewall with timed recovery. See [security](security.md).

### Future service policy — not implemented

| Source role | Destination role | Intended policy |
|---|---|---|
| ADMIN | APP / DMZ | Selected management ports only |
| DMZ | APP | Explicit application ports only |
| DMZ / APP | ADMIN | Deny by default |
| Workloads | Physical management / Mint | Deny by default, minimal explicit exceptions |
| Internal zones | Internet | Selected outbound traffic |
| Internet | Internal zones | Deny unsolicited inbound traffic |

These roles preserve the S02 design requirements, not its superseded VLAN mapping. Exact application flows must be defined before implementation.

## 8. Evidence and limits

Observed `bridge vlan show` excerpt:

```text
fwpr101p1         1 PVID Egress Untagged
                  20
                  30
                  40
tap120i0          20 PVID Egress Untagged
tap130i0          30 PVID Egress Untagged
```

OPNsense routing table contained `default 192.168.137.1 ... vtnet0` and all three connected VLAN /24s. The former 10.0.0.0/24 route was absent after cleanup. Both VMs booted with the expected IP and default gateway via Cloud-init. ARP resolution to the local gateway succeeded even before ICMP was allowed.

See [security policy and test results](security.md) and [manual deployment and recovery](deployment.md). IPv6 end-to-end security and native VLAN removal remain open. Host protection and host-level restart persistence were tested in S04; workload connectivity after reboot was not repeated.

## 9. Network validation plan

| Requirement | S03/S04 status |
|---|---|
| PVE-01 reachable from Mint | Passed; fresh SSH and HTTPS after restart with firewall enabled |
| Workloads reach their own gateway | Passed for VLANs 20 and 30; VLAN 40 pending |
| Inter-VLAN routing with explicitly authorized traffic | Passed using temporary SERVICES-to-TESTS SSH rule; rule disabled afterward |
| Prohibited inter-VLAN flows blocked | Passed for tested ICMP and TCP flows between VLANs 20 and 30 |
| Approved outbound web traffic | Passed on both Debian VMs |
| Unauthorized workload access to Mint and PVE | Passed for tested IPv4 flows; independent host controls added and sampled |
| PVE-01 management independent of OPNsense | Passed with OPNsense stopped, including after PVE and Mint restarts |
| PVE-02 management access | Pending deployment |
| PVE-02 access to authorized PVE-01 services | Pending deployment |
| Packet path matches architecture | Routing, VLAN membership and NAT configuration checked; full packet capture not performed |
| Persistence after restart | Host configuration and network lifecycle passed; workload post-reboot regression pending |

Record expected and observed results and relevant evidence for each future test.

## 10. Open items and next steps

**S04 delivered:** tested timed PVE rollback, host management firewall, persistent Mint input and forwarding guards, manually activated route/NAT lifecycle, conflict rollback, Docker connectivity and host restart checks. See [validation](../tests/network-validation.md). Full KVM guest and console regression remain pending.

**Further network validation:** residual native VLAN 1, IPv6 policy, ADMIN VLAN workload tests, DNS ACL and DNSSEC validation, DHCP/Dnsmasq review, centralized NTP, secure external configuration backups.

**Future architecture:** exact PVE-02 management network and access path, L3 interconnection, final workload addressing, routing ownership and return routes, internal NAT requirements, Mint/libvirt isolation, application-specific traffic requirements and final DMZ/management addressing. The initial Terraform and Ansible workflow is implemented and validated; see automation.md for coverage and remaining limitations.

The S03 WAN addressing, gateway, VLAN-aware bridge and tagged VLAN allocation are implemented; they are no longer unresolved S02 design items. Remaining limitations are intentional and must not be presented as completed controls.
