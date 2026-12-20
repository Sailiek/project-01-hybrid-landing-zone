# Manual network deployment and recovery (S03–S04)

This is the observed manual foundation for future IaC, not a turnkey installer. Adapt to existing configuration and verify before applying changes. Preserve recovery access. No secrets belong in Git.

## Prerequisites

PVE 9.x with a Debian cloud-init template (9000, local-lvm, guest agent installed), OPNsense VM 101, Mint with configured Ethernet/Wi-Fi and local network lifecycle utilities (S04). Actual version observed for OPNsense: 26.7.4_1. Review [network](network.md) and [security](security.md).

## Initial configuration sequence

1. Back up `/etc/network/interfaces`, VM 101 configuration and OPNsense `/conf/config.xml` privately. Configure `vmbr1` as documented, then `ifreload -a`; verify `vlan_filtering=1` and management remains reachable. With VM 101 stopped, configure net1 on vmbr1 with trunks 20;30;40, retaining its MAC, then start the VM.
2. Use OPNsense console to configure WAN static 192.168.137.20/24, gateway 192.168.137.1. Verify route and DNS/Internet from firewall. Check for address conflict beforehand.
3. For an existing isolated LAN at 10.0.0.1/24, with no other workload and PVE IPv4 forwarding off, temporarily add `10.0.0.254/24` to vmbr1 on PVE. On Mint, `ssh -N -o ExitOnForwardFailure=yes -L 127.0.0.1:8443:10.0.0.1:443 server`. Open HTTPS localhost:8443 and verify certificate fingerprint. Configure administrator account, key-only SSH and WAN management restrictions as in security.md. Verify direct access before closing tunnel and deleting temporary IP on PVE (`ip addr del 10.0.0.254/24 dev vmbr1`).
4. Create VLAN devices with parent vtnet1, assign them, set static gateways, enable interfaces. Disable obsolete permissive LAN rule and anti-lockout only after direct access verified, remove IP configuration from parent while keeping interface active. Review old DHCP and NAT settings. Apply firewall policy and verify DNS/HTTP/HTTPS and blocked paths.

## Provisioning the two test VMs

Run on PVE only when IDs are free and template prerequisites hold. Transfer a public workload key to `/root/homelab-backups/homelab_workloads_ed25519.pub` over SSH; never transfer the private key.

```bash
qm clone 9000 120 --name vm-services-01 --full 0
qm clone 9000 130 --name vm-tests-01 --full 0
for id in 120 130; do
  vlan=$((id-100))
  qm set "$id" --cores 1 --memory 1024
  qm set "$id" --net0 "virtio,bridge=vmbr1,tag=$vlan"
  qm set "$id" --ipconfig0 "ip=192.168.$vlan.10/24,gw=192.168.$vlan.1"
  qm set "$id" --nameserver "192.168.$vlan.1"
  qm set "$id" --ciuser labadmin --sshkeys /root/homelab-backups/homelab_workloads_ed25519.pub --ciupgrade 0
  qm cloudinit dump "$id" user
  qm cloudinit dump "$id" network
done
```

Start one VM at a time; check memory and storage after startup. Validate `qm guest exec ID -- cloud-init status`, `ip -br addr`, `ip route`, `id labadmin`, `systemctl is-active ssh` via Guest Agent. Compare each host key fingerprint (`qm guest exec ID -- ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub`) with client prompt before trusting it; ensure fingerprints differ. Set SSH client aliases and validate fresh connections. Disable package upgrade on first boot to avoid blocking initialization before egress is ready; apply controlled updates later.

SSH hardening drop-in on Debian (`/etc/ssh/sshd_config.d/00-homelab-hardening.conf`):

```text
PermitRootLogin no
PasswordAuthentication no
KbdInteractiveAuthentication no
PubkeyAuthentication yes
```

On PVE use `PermitRootLogin prohibit-password` instead. Validate `sshd -t`, `sshd -T`, reload `ssh`, and test a fresh session before closing the original. This changes SSH authentication, not web GUI authentication.

## Operational start/stop (existing lab, S04)

The commands below assume the locally installed, root-owned workstation tools and matching configuration. These machine-specific scripts and raw configurations are maintained privately; this is an operational description, not a public installer.

1. Power on PVE-01; verify direct SSH and web management from Mint with the lab isolated.
2. On Mint run `homelab start`, then `homelab status`. Expect active lab guard, configured NAT/forwarding and 3/3 routes.
3. On PVE start `qm start 101`; wait for OPNsense initialization and check its console or authorized management access. WAN ICMP from Mint is intentionally not required.
4. Start `qm start 120` and `qm start 130` in order; verify guest addresses and routes, SSH using the correct workload identity, HTTPS and representative denied flows.
5. Shut down workloads first (`qm shutdown 120 --timeout 60`, `qm shutdown 130 --timeout 60`); verify stopped. Then shut down 101 and verify stopped. Optionally power off PVE.
6. On Mint run `homelab stop` and `homelab status`: guard isolated, no NAT rules, 0/3 routes. Confirm Mint Internet and direct PVE administration remain available if PVE is powered on.

`homelab start` closes the guard, creates routes, configures NAT/forwarding and opens the restricted guard last. On command failure it attempts cleanup; `stop` closes the guard first. The orchestrator uses a lock for its own operations. Direct component calls are not covered by that lock. The route marker is local protocol 99; conflicting main-table routes are refused rather than overwritten. Runtime routes and NAT are intentionally not restored at boot.

## Recovery / resource constraints

S04 PVE firewall is enabled/running. Before future high-risk modifications, prepare verified copies of cluster and host rules, a root-owned restore/reload script and a timed rollback independent of the current SSH session. Test the timer, inspect generated chain order, use a fresh connection, test negative flows, then cancel rollback. Verify backup files and service logs. A first-position DROP was deliberately tested and recovered via timed rollback. Keep external private backups and an independent recovery path; the local copies alone do not cover disk loss.

Mint guard services start with restrictive policies; do not enable or reload a ruleset-flushing service or flush Docker/libvirt tables. Check actual nftables rules in addition to service status. If lifecycle startup fails, inspect component status, routes and tagged rules; resolve only the relevant conflict and retry. Rollback is best effort, not a guarantee under all failures.

Monitor RAM and LVM-thin data/metadata; S03 pre-start observation was 3.93% data and 1.25% metadata used, not a current capacity guarantee. Full post-reboot workload and libvirt guest regression remain pending. See [validation](../tests/network-validation.md).

## S08 — Safe infrastructure lifecycle

The Proxmox native pve-guests service handles normal host shutdown.

For additional protection, scripts/proxmox/homelab-poweroff
provides an administrator-controlled shutdown procedure.

Configure startup ordering as root on Proxmox:

```bash
qm set 101 --startup order=1,down=180
qm set 140 --startup order=2,down=180
qm set 150 --startup order=2,down=180
```

Install the versioned script on Proxmox with root ownership
and mode 0750 under /usr/local/sbin/homelab-poweroff.

Supported operations:

- --check: inspect active guests.
- --guests-only: gracefully stop guests without powering off PVE.
- --poweroff: power off PVE only when all guests are stopped.

### Operational scope and safety

This script is a node-wide shutdown utility intended for a dedicated
Proxmox homelab node. It operates on all active local QEMU and LXC
guests, not only Terraform-managed workloads.

Before execution:

- Inspect active guests using `--check`.
- Confirm that every active guest can be safely stopped.
- Verify that VMID 101 corresponds to the OPNsense appliance.
- Ensure no concurrent administrative or provisioning operation is running.

The `--guests-only` mode has the same node-wide guest scope.

Workloads are stopped before OPNsense. Forced guest shutdown is
disabled. Errors or remaining active guests abort the procedure.

Direct host shutdown commands can bypass this protection.
Concurrent operations outside the script are not covered by its lock.

## S08 — Configuration recovery checkpoint

Private recovery artifacts are maintained outside Git under
~/.config/homelab/backups/.

The S08 checkpoint includes Terraform state, OPNsense XML,
Proxmox VM configurations, network interfaces, storage settings
and datacenter and host firewall configurations.

Files are protected with restrictive permissions and checked
against a SHA-256 manifest.

Recovery sequence:

1. Restore hypervisor management, storage and networking.
2. Recover the OPNsense configuration.
3. Rebuild the Debian template and recover Terraform state.
4. Reconcile actual resources with Terraform before applying changes.
5. Provision missing workloads and apply administrator lifecycle settings.
6. Apply Ansible and validate connectivity and security controls.

Guest shutdown and restart were tested successfully.
Full disaster recovery, disk restoration and off-site backups
remain outside the MVP validation scope.
