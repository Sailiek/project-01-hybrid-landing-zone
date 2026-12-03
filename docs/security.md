# Security policy and validation

Status: initial IPv4 policy implemented and tested on 28 November 2026. Host-level defense in depth is incomplete. This is not a production security certification.

## Administration

- Mint (192.168.137.1/32) can initiate TCP 22 and 443 to OPNsense WAN and TCP 22 to the two managed workload IPs only. `LAB_WORKLOADS` contains 192.168.20.10 and 192.168.30.10, not whole subnets.
- OPNsense uses `labadmin`, a dedicated ED25519 client key, root SSH disabled, password SSH disabled, sudo elevation. Debian uses `labadmin`, a workload key, root/password/keyboard-interactive SSH disabled. Proxmox retains root SSH with public-key authentication only. Dedicated keys are kept on the workstation; private keys and raw appliance configuration are never published.
- The initial OPNsense GUI was reached using a temporary address on the hypervisor and loopback-bound SSH port forwarding. The temporary route/address and tunnel were removed after direct access was tested.
- WAN uses RFC1918 addressing, so private-network automatic WAN blocking must be disabled; explicit inbound policy remains restrictive. Prior permissive WAN and floating rules were disabled. No custom port redirection appeared in the active PF NAT output.

## Workload firewall policy

For each of SERVICES and TESTS, inbound IPv4 quick rules, in order (source = corresponding VLAN network):

| Order | Action | Destination | Protocol / port |
|---:|---|---|---|
| 1 | Pass | Own interface address | ICMP echo request |
| 2 | Pass | Own interface address | TCP/UDP 53 |
| 3 | Block | This firewall | Any |
| 4 | Block | NON_PUBLIC_NETWORKS | Any |
| 5 | Pass | NOT NON_PUBLIC_NETWORKS | TCP WEB_PORTS |
| 6 | Implicit deny | Any | Any |

Logging enabled for custom rules. `WEB_PORTS`: 80, 443. `PRIVATE_NETWORKS`: 10/8, 172.16/12, 192.168/16. `NON_PUBLIC_NETWORKS`: PRIVATE_NETWORKS, WAN network, 0/8, 100.64/10, 127/8, 169.254/16, 224/4, 240/4. This list is deliberately not exhaustive; it does not guarantee every permitted destination is globally routable. No new ADMIN rule was added. This is port/IP filtering, not application-aware filtering; DoH and tunneling over permitted ports remain possible.

## Validation record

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

## Known limitations and next security milestone

- Proxmox native firewall activation initially preserved connectivity but allowed OPNsense to reach PVE 22/8006. The generated `management` IPSet included both the auto-detected local /24 and the Mint /32. An attempted broad DROP rule was placed first in the actual host rule list, causing new SSH connections to fail. Firewall was stopped and persistently disabled; SSH/GUI recovered. Do not claim independent PVE host filtering is delivered.
- Mint UFW is inactive; input and forward chains observed with ACCEPT policy. Docker/libvirt/lanshare rules coexist. Independent workstation input and forwarding protections are not delivered. Do not flush existing rules or enable UFW blindly.
- Native VLAN 1 remains on trunk, ADMIN has no test VM, IPv6 scope is not fully validated, NTP clients are unsynchronized. Routes on Mint are runtime-only. Cold boot and full reproducibility tests remain pending.
- Next: verified rollback before host firewall changes, inspect generated rules and order, constrain Wi-Fi-to-lab forwarding and local input, test non-regression and persistence. Physical keyboard recovery is unreliable; do not rely solely on it.
