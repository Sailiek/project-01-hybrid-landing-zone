variable "proxmox_endpoint" {
  description = "Proxmox VE API endpoint"
  type        = string
}

variable "test_vm" {
  description = "Terraform-managed test VM configuration"

  type = object({
    vm_id       = number
    name        = string
    node_name   = string
    template_id = number
    pool_id     = string
    bridge      = string
    vlan_id     = number
    ipv4        = string
    gateway     = string
    cores       = number
    memory      = number
    started     = bool
  })
}

variable "ssh_public_key_path" {
  description = "Path to the workload SSH public key"
  type        = string
}


variable "opnsense_endpoint" {
  description = "OPNsense API endpoint"
  type        = string
}
