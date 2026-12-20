# Infrastructure Automation Workflow

Implemented provisioning and configuration workflow.

```mermaid
flowchart TD
    GIT["Version-controlled configuration"]
    TF["Terraform"]
    PVE["Proxmox API"]
    OPN["OPNsense API"]
    ALIAS["LAB_WORKLOADS alias"]
    INV["Generated Ansible inventory"]
    CI["Cloud-init"]
    VMS["Debian VMs 140 / 150"]
    ANS["Ansible"]
    SEC["SSH · nftables · auditd · NTP"]

    GIT --> TF
    TF -->|"Provisioning"| PVE
    TF -->|"Alias management"| OPN
    OPN --> ALIAS
    PVE --> CI
    CI --> VMS
    TF -->|"Inventory output"| INV
    INV --> ANS
    GIT --> ANS
    ANS -->|"Baseline and hardening"| VMS
    VMS --> SEC

    classDef automation fill:#dbeafe,stroke:#2563eb,color:#1e40af
    classDef security fill:#dcfce7,stroke:#16a34a,color:#166534
    class TF,ANS automation
    class SEC,ALIAS security
```

Terraform and Ansible are executed as separate operator-controlled
steps. Terraform exports the inventory consumed by Ansible.

The Proxmox installation, source template, initial network
configuration and API identities are existing bootstrap prerequisites.

See [automation documentation](../docs/automation.md).
