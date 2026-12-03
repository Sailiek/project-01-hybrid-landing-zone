# ADR-002 — Independent network security and on-demand lifecycle

**Status:** Accepted — implemented locally, representative validation completed (S04, 2026-12-03)

## Context

The workstation is both a personal computer and upstream gateway. Docker/libvirt manage their own networking. OPNsense cannot protect traffic that bypasses it on the shared WAN/management segment. An earlier host firewall change caused SSH lockout.

## Decision

Use layered controls: OPNsense for routed workload policy, native Proxmox firewall for host management, separate nftables INPUT and scoped FORWARD guards on Mint. Keep IPv4 forwarding enabled; deny lab transit at boot, install routes and NAT only on demand. Retain iptables compatibility rules for current Docker integration. Coordinate components with a local root-owned orchestrator and a lock. Close the guard before changes and open it last; attempt cleanup on reported startup failure. Test timed rollback independently of SSH before risky PVE changes.

## Alternatives

- OPNsense alone: cannot cover direct host or shared-L2 paths.
- Global firewall replacement/flush: risks disrupting Docker/libvirt and workstation networking.
- Toggle global IP forwarding: conflicts with other virtualization uses.
- Always-on NAT/routes: unnecessary exposure and coupling for an on-demand lab.

## Consequences

Management remains available with OPNsense and lab Internet sharing stopped. Workstation and lab policies can be changed independently. Runtime networking can be recreated without reboot or manual route entry. Operational complexity increases through multiple firewall managers, fixed interface bindings and local scripts. IP-based trust is not spoofing-resistant; full IPv6 and KVM validation remain open. No universal transactional rollback or production HA is provided.

## Evidence

See [S04 validation](../../tests/network-validation.md): timed PVE recovery, lifecycle idempotence, route-conflict recovery, Docker non-regression and sequential host reboot checks.
