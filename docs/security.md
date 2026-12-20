# Security policy and validation

Status: initial IPv4 policy implemented on 28 November 2026; independent host controls and representative regression tests added on 3 December 2026. This is not a production security certification.

## Administration

- Mint (192.168.137.1/32) can initiate TCP 22 and 443 to OPNsense WAN and TCP 22 to workload IPs listed in `LAB_WORKLOADS` only. Terraform manages this alias, retaining the two historical addresses (192.168.20.10 and 192.168.30.10) and adding the declared workloads (192.168.20.140 and 192.168.30.150 in the current lab), not whole subnets.
- OPNsense uses `labadmin`, a dedicated ED25519 client key, root SSH disabled, password SSH disabled, sudo elevation. Debian uses `labadmin`, a workload key, root/password/keyboard-interactive SSH disabled. Proxmox retains root SSH with public-key authentication only. Dedicated keys are kept on the workstation; private keys and raw appliance configuration are never published.
- The initial OPNsense GUI was reached using a temporary address on the hypervisor and loopback-bound SSH port forwarding. The temporary route/address and tunnel were removed after direct access was tested.
- WAN uses RFC1918 addressing, so private-network automatic WAN blocking must be disabled; explicit inbound policy remains restrictive. Prior permissive WAN and floating rules were disabled. No custom port redirection appeared in the active PF NAT output.

## Workload firewall policy

For each of SERVICES and TESTS, inbound IPv4 quick rules, in order (source = corresponding VLAN network):

| Order | Action | Destination | Protocol / port |
|---:|---|---|---|
| 1 | Pass | Own interface address | ICMP echo request |
| 2 | Pass | Own interface address | TCP/UDP 53 |
| 3 | Pass | Own interface address | UDP 123 (NTP, added in S07) |
| 4 | Block | This firewall | Any |
| 5 | Block | NON_PUBLIC_NETWORKS | Any |
| 6 | Pass | NOT NON_PUBLIC_NETWORKS | TCP WEB_PORTS |
| 7 | Implicit deny | Any | Any |

Logging is enabled selectively on custom rules. `WEB_PORTS`: 80, 443. `PRIVATE_NETWORKS`: 10/8, 172.16/12, 192.168/16. `NON_PUBLIC_NETWORKS`: PRIVATE_NETWORKS, WAN network, 0/8, 100.64/10, 127/8, 169.254/16, 224/4, 240/4. This list is deliberately not exhaustive; it does not guarantee every permitted destination is globally routable. No new ADMIN rule was added. This is port/IP filtering, not application-aware filtering; DoH and tunneling over permitted ports remain possible.

## S03 validation record (historical)

Results below are transcribed from observed terminal output, not an automated test suite. PASS/BLOCK describe observed behavior, not exhaustive proofs.

| Test | VLAN 20 | VLAN 30 |
|---|---|---|
| Default-deny baseline: external, management and peer ping | No replies | No replies |
| Local gateway ARP | REACHABLE | REACHABLE |
| Local gateway ICMP after rule addition | 0% loss | 0% loss |
| `getent ahostsv4 deb.debian.org` | IPv4 returned | IPv4 returned |
| HTTPS to Debian | HTTP/2 200 | HTTP/2 200 |
| HTTP to Debian | HTTP/1.1 200 | HTTP/1.1 200 |
| ICMP to Mint, PVE, firewall WAN, public test IP | 100% loss | 100% loss |
| TCP 443 firewall WAN / 8006 PVE | Timeout | Timeout |
| TCP 22 to Mint, PVE, firewall WAN | Unreachable | Unreachable |
| Peer VLAN ICMP / TCP 22 | No replies / 124 | No replies / 124 |
| Mint SSH as labadmin | Success | Success |
| Root SSH attempt | Permission denied | Permission denied |

Firewall logs showed default-deny blocks including UDP DNS before DNS was allowed and UDP 123 NTP attempts afterwards. The individual ICMP/TCP log correlations are not fully archived. Direct Mint access to OPNsense SSH/HTTPS succeeded; PVE-to-OPNsense WAN management ports 22/443 and old port 8080 timed out, with blocks observed. OPNsense root/password authentication attempts failed. PVE key-only login succeeded, password-only attempt failed.

### Stateful experiment

A temporary SERVICES rule allowed TCP 22 from 192.168.20.10/32 to 192.168.30.10/32 before the non-public block. TCP connection test returned 0 in the allowed direction and 124 in reverse. PF showed ESTABLISHED:ESTABLISHED followed by TIME_WAIT:TIME_WAIT for the allowed pair. The temporary rule was disabled; targeted state cleanup returned 0 (states already absent), and a new connection from SERVICES to TESTS again timed out (124). Mint administration state remained present.

### Outbound NAT evidence

`pfctl -sn` showed automatic WAN NAT rules for all three VLAN networks to `(vtnet0:0)`, with source port range 1024:65535, plus automatic ISAKMP rules. VLAN 20 and 30 Internet connectivity was tested; VLAN 40 was not.

## S04 — Independent host protection

### PVE-01

Datacenter firewall enabled with input DROP/output ACCEPT. A trusted management /32 is used in explicit host rules on vmbr0: TCP 22, TCP 8006 and ICMP from Mint, followed by a logged DROP. The legacy backend is retained. Generated chain order was inspected; the final DROP precedes later automatic management allowances. Loopback and established traffic are handled by generated rules. This is not anti-spoofing on the shared L2 network.

Before modifying rules, a systemd transient timer was tested independently of SSH. Private copies of the cluster and host configuration and a restore/reload script were prepared. A deliberate first-position DROP reproduced loss of fresh SSH while an existing session survived; timed restore returned the known-good restrictive policy. File diffs and fresh SSH confirmed recovery. This reproduces a plausible S03 failure mechanism, not definitive historical causation.

### Linux Mint

Separate nftables tables: `inet mint_guard` (INPUT, default DROP) and `inet lab_guard` (FORWARD, default ACCEPT outside the lab interface). Input exceptions cover loopback, established/related, Wi-Fi DHCP replies, ICMP/ICMPv6 and scoped libvirt DNS/DHCP; invalid and remaining unsolicited input are dropped. A temporary HTTP listener was reachable locally but not from PVE; counters increased. Both guards are loaded by dedicated systemd services without flushing unrelated tables.

The lab guard defaults to dropping transit in both directions involving the lab Ethernet. Active mode allows IPv4 from the WAN/management subnet toward the Wi-Fi uplink and established/related replies; it drops invalid packets, outbound RFC1918/link-local destinations and other lab transit. It does not filter Mint-originated traffic or same-L2 switching. This destination list is not an exhaustive public-address allowlist. OPNsense separately restricts workload egress to web ports and local DNS. No unsolicited inbound lab forwarding is authorized by the guard; external-origin negative testing remains pending.

IPv4 forwarding persists for Docker/libvirt; NAT is not a security policy. Compatibility rules in DOCKER-USER (or FORWARD fallback) and MASQUERADE are installed only on demand. The stock nftables service is not used because its ruleset flush would interfere with other managers. Docker DNS/HTTPS was verified before and after restart; full libvirt guest validation remains pending.

## Known limitations and next security milestone

- IPv6 link-local addresses remain on PVE bridges; full IPv6, native VLAN 1, ADMIN, anti-spoofing and management/WAN separation require review.
- PVE root key-only SSH remains; web/VM console functionality beyond sampled HTTPS access and direct negative tests from OPNsense after S04 are not fully retested.
- Host recovery requires external backups and an independent recovery path; abrupt process termination and late partial failures of the workstation orchestrator are not tested.
- DNS ACL/DNSSEC, DHCP/Dnsmasq, full KVM guest and comprehensive workload post-reboot regression remain pending.
- Fixed interface names and Docker-chain compatibility are local constraints. No stock ruleset flush; no claim of production-grade security.

See [ADR-002](decisions/ADR-002-network-security.md) and [S04 validation](../tests/network-validation.md).

## S07 — Automated workload hardening

Both Terraform-managed Debian workloads receive a shared security
configuration through the Ansible hardening role.

- SSH: public-key authentication only, root login disabled,
  forwarding disabled and authentication attempts limited.
- nftables: default-deny input and forwarding, with SSH permitted
  from the administration workstation (192.168.137.1).
- IPv4 and IPv6 filtering through an inet firewall table.
- Targeted auditd rules for SSH, firewall, identity and privilege
  configuration changes.
- Centralized NTP synchronization through the local OPNsense gateway.

Firewall changes were deployed using a canary approach and a timed
rollback mechanism. Dedicated workload filtering complements
OPNsense segmentation by protecting against intra-VLAN connections.

The current policy retains outbound allow at workload level;
inter-network and Internet filtering remain the responsibility
of OPNsense.

Full IPv6 end-to-end validation and automatic remediation of
runtime firewall rule drift remain outside the validated scope.
