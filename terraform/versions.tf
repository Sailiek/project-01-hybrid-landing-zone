terraform {
  required_version = ">= 1.17.3, < 2.0.0"

  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = "0.125.2"
    }
    opnsense = {
      source  = "browningluke/opnsense"
      version = "0.26.0"
    }
  }
}
