# Network validation — S04 (2026-12-03)

Manual observations from the existing PVE-01 lab, not an automated suite. PASS means the expected outcome was observed for the sampled flow; timeout does not alone identify the blocking device.

## Host and lifecycle tests

| Test | Expected / observed | Result |
|---|---|---|
| Timed rollback independent of SSH | Timer executed after session closed | PASS |
| PVE injected first DROP | Fresh SSH timeout; existing session retained | PASS |
| PVE timed restore | Fresh SSH succeeds; saved configuration diff empty; firewall enabled | PASS |
| Mint → PVE | Fresh SSH succeeds; HTTPS GET 200 | PASS |
| Mint → PVE TCP 111 | Timeout; DROP counter increased during initial test | PASS |
| PVE → Mint temporary HTTP 8888 | Local Mint GET works; remote timeout; DROP counter increased | PASS |
| Lab guard inactive, NAT configured | PVE public ICMP 100% loss; direct admin available | PASS |
| Lab guard active | PVE public ping and HTTPS work; upstream private gateway ping blocked | PASS |
| Guard counters (initial active test) | 3 private destination drops, 19 outbound accepts, 17 return accepts | PASS |
| Double lifecycle start | Exit 0; three routes and three tagged iptables rules | PASS |
| Double lifecycle stop | Exit 0; routes and tagged rules absent; forwarding remains 1 | PASS |
| Foreign blackhole route conflict | Start exit 1; rollback leaves guard isolated, no owned routes/NAT; foreign route retained | PASS |
| Remove conflict and retry | Start exit 0 | PASS |
| Docker temporary Alpine container | DNS and HTTPS successful, including after Mint reboot | PASS |

## Workload regression before host restarts

Both Debian VMs booted with expected IPv4 configuration and gateway. SSH from Mint using configured workload aliases succeeded. The direct-IP authentication failure was resolved using the correct existing client identity, without changing guest configuration.

| Flow | Probe | SERVICES | TESTS |
|---|---|---|---|
| Workload → public Internet | HTTPS | 200 | 200 |
| Workload → public IP | ICMP | 100% loss | 100% loss |
| Workload → Mint/PVE | ICMP | 100% loss | 100% loss |
| Workload → PVE | TCP 22 / HTTPS 8006 | Timeout / timeout | Timeout / timeout |
| Workload → peer VLAN | ICMP / TCP 22 | 100% loss / exit 124 | 100% loss / exit 124 |
| Workload → upstream gateway | ICMP / TCP 53 | 100% loss / exit 124 | 100% loss / exit 124 |

TCP probes used `timeout 3 bash -c 'echo > /dev/tcp/HOST/PORT'`; exit 124 means deadline exceeded. OPNsense pflog confirmed incoming WAN ICMP from Mint blocked. Later Mint forwarding counters showed 498 outbound and 482 return accepts, no private destination drops in that sample; the exact blocker for each workload probe was not individually traced.

## Persistence

VMs shut down cleanly, network lifecycle stopped; PVE rebooted first, Mint second.

| Check | Observation |
|---|---|
| PVE restart | Uptime reset; bridge addresses/default route and firewall files retained; enabled/running |
| PVE management | Fresh SSH succeeds, HTTPS GET 200 (HEAD returned 501), TCP 111 timeout |
| Mint restart | Ethernet address/default route retained, IPv4 forwarding 1 |
| Mint guards | Both enabled/active, both tables present, INPUT policy DROP, lab isolated |
| Default lab state | No configured NAT or lab routes; PVE Internet ping fails; Mint Internet and SSH work |
| Post-reboot lifecycle | Start restores routes/NAT and public connectivity; private gateway ping blocked; stop restores isolation and cleans rules/routes |
| Final state | PVE reachable; OPNsense and workloads stopped; lab isolated |

## Coverage limits

No exhaustive firewall verification, automated suite, external-source unsolicited traffic test, full IPv6 test, ADMIN VM test, post-reboot workload regression or full KVM guest regression. PVE console functionality and direct negative probes from OPNsense after S04 remain to be checked. Conflict recovery was tested before NAT installation, not at every possible failure point or after abrupt termination. Private backups exist locally; external restoration is pending.

## S06 — Multi-workload validation (19 December 2026)

| Source | Destination | Protocol | Expected | Observed |
|---|---|---|---|---|
| Admin workstation | VM 140 | SSH | Allow | PASS |
| Admin workstation | VM 150 | SSH | Allow | PASS |
| VM 140 | Internet | IPv4 HTTPS | Allow | HTTP 200 |
| VM 150 | Internet | IPv4 HTTPS | Allow | HTTP 200 |
| VM 140 | VM 150 | TCP/22 | Block | Timeout (124) |
| VM 150 | VM 140 | TCP/22 | Block | Timeout (124) |
| VM 140 | Proxmox management API | TCP/8006 | Block | Timeout (124) |
| VM 150 | Proxmox management API | TCP/8006 | Block | Timeout (124) |

Both workloads successfully resolved DNS names and received the Ansible
baseline. The second Ansible execution reported no changes.

These results demonstrate the tested flows, not exhaustive network
security or IPv6 connectivity.


## S07 — Workload hardening validation (19 December 2026)

| Test | Result |
|---|---|
| Effective SSH security policy on both managed workloads | PASS |
| Fresh SSH connection from Mint to both workloads | PASS |
| nftables active on both workloads | PASS |
| DNS resolution and outbound HTTPS after hardening | PASS (HTTP 200) |
| VM 140 to VM 150 TCP/22 | Blocked (timeout 124) |
| VM 150 to VM 140 TCP/22 | Blocked (timeout 124) |
| VM 120 to VM 140 TCP/22 within VLAN 20 | Blocked (timeout 124) |
| VM 140 aggregate nftables DROP counter during intra-VLAN test | Increased from 6 to 8 packets |
| Firewall persistence after VM 150 restart | PASS |
| Nine audit rules loaded on both workloads | PASS |
| Audit events generated by temporary file creation and deletion on VM 140 | PASS |
| VM 140 NTP synchronization via 192.168.20.1 | PASS |
| VM 150 NTP synchronization via 192.168.30.1 | PASS |
| Full Ansible idempotence test on both workloads | PASS (changed=0, failed=0) |

The intra-VLAN probe used a direct route through eth0, without
routing through OPNsense. The timeout and increase in the aggregate
nftables DROP counter support enforcement by the workload firewall.

SSH and firewall deployments used canary validation. For the firewall,
a timed rollback was scheduled and cancelled after successful access
and ruleset verification.

## S08 — Lifecycle and persistence validation

| Test | Result |
|---|---|
| Proxmox native shutdown logs | PASS |
| Startup ordering configured with scoped administration | PASS |
| Active guest detection | PASS |
| Graceful guest shutdown without forced stop | PASS |
| OPNsense stopped after workloads | PASS |
| Empty guest verification | PASS |
| Guest restart and SSH connectivity | PASS |
| SSH hardening persistence | PASS |
| nftables and auditd persistence | PASS |
| Local NTP synchronization after convergence | PASS |
| Terraform no-change plan | PASS |
| Ansible idempotence on both workloads | PASS — 15 tasks, 0 changes each |
| Backup XML and JSON validation | PASS |
| Backup SHA-256 verification | PASS — 10 files |
| Physical poweroff through the new wrapper | PASS — S09 |
| Forced failure-path test of the new wrapper | Not performed |
| Full disaster recovery restoration | Not performed |

## S09 — Final release validation (20 December 2026)

| Test | Result |
|---|---|
| Terraform formatting and validation | PASS |
| Ansible playbook syntax | PASS |
| Shutdown wrapper Python syntax | PASS |
| Local README and diagram links | PASS |
| Independent static repository audit | 0 P0, 5 P1 addressed |
| Graceful shutdown of VMs 140 and 150 | PASS |
| OPNsense stopped last | PASS |
| No remaining active guests | PASS |
| Physical PVE-01 poweroff confirmed | PASS |
| Mint network lifecycle stopped | PASS |
| Lab networking returned to isolated mode | PASS |
| Lab routes removed | PASS — 0/3 configured |
