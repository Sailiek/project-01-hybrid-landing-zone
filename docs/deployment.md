# Manual network deployment and recovery (S03)

This is the observed manual foundation for future IaC, not a turnkey installer. Adapt to existing configuration and verify before applying changes. Preserve recovery access. No secrets belong in Git.

## Prerequisites

PVE 9.x with a Debian cloud-init template (9000, local-lvm, guest agent installed), OPNsense VM 101, Mint with configured Ethernet/Wi-Fi and existing `lanshare` utility. Actual version observed for OPNsense: 26.7.4_1. Review [network](network.md) and [security](security.md).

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

## Operational start/stop (existing lab)

On Mint start existing `lanshare` and verify status. Power on PVE, check its SSH and GUI, start VM 101, wait for working OPNsense WAN and administration. Add runtime routes on Mint (fish):

```fish
for vlan in 20 30 40
    sudo ip route replace 192.168.$vlan.0/24 via 192.168.137.20 dev enp0s31f6
end
```

Start 120 and 130 sequentially, check guest status and reconnect. Verify gateway, DNS, HTTP/HTTPS, management blocks and inter-VLAN blocks. This exact cold-start sequence has not yet been tested end-to-end.

Shutdown on PVE: `qm shutdown 120 --timeout 60`, `qm shutdown 130 --timeout 60`, verify stopped; then `qm shutdown 101 --timeout 60`, verify stopped. Optionally `systemctl poweroff` on PVE. Delete the three runtime routes on Mint and execute `lanshare stop`, `lanshare status`; verify local Internet remains working. Do not flush Docker/libvirt rules. Do not force shutdown without diagnosis.

## Recovery / resource constraints

S03 final PVE firewall state: disabled/stopped with the broad DROP rule disabled. The host firewall is not validated. Before future activation establish and test timed rollback plus an independent recovery path. Inspect generated rules and counters, not only GUI. Preserve private backups outside Git. Thin pool reported 3.93% data and 1.25% metadata used before VM startup; logical volumes are overprovisioned. Monitor pool and RAM; 2.6 GiB available immediately after startup is a point-in-time measurement, not guaranteed capacity.
