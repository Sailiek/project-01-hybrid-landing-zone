# Network and Security Architecture

Implemented v1.0.0 topology on PVE-01.

```mermaid
flowchart TD
    NET["External network / Internet"]
    MINT["Linux Mint — Administration and NAT"]

    NET --- MINT

    subgraph PVE["PVE-01 — Physical Proxmox"]
        WAN["vmbr0 — 192.168.137.0/24"]
        MGMT["Proxmox management — 192.168.137.10"]
        FW["OPNsense — VM 101"]
        LAN["vmbr1 — VLAN-aware bridge"]

        WAN --- MGMT
        WAN --- FW
        FW ---|"802.1Q trunk"| LAN

        LAN --- V20["VLAN 20 — SERVICES"]
        LAN --- V30["VLAN 30 — TESTS"]
        LAN --- V40["VLAN 40 — ADMIN reserved"]

        V20 --- W140["VM 140 — 192.168.20.140"]
        V30 --- W150["VM 150 — 192.168.30.150"]
        V20 --- W120["VM 120 — Historical workload"]
        V30 --- W130["VM 130 — Historical workload"]
    end

    MINT ---|"Direct Ethernet"| WAN

    classDef firewall fill:#fef3c7,stroke:#d97706,color:#92400e
    classDef workload fill:#dcfce7,stroke:#16a34a,color:#166534
    classDef reserved fill:#f3f4f6,stroke:#9ca3af,stroke-dasharray:5 5,color:#4b5563
    class FW firewall
    class W140,W150 workload
    class V40,W120,W130 reserved
```

The management path remains independent of OPNsense routing.
The two Terraform-managed workloads have independent host-level
security controls in addition to the OPNsense firewall.

See [network policy](../docs/network.md) and
[security policy](../docs/security.md).
