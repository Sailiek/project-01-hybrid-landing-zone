variable "proxmox_endpoint" {
  description = "Proxmox VE API endpoint"
  type        = string
}

variable "workloads" {
  description = "Terraform-managed workloads"

  type = map(object({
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
    group       = string
  }))
  validation {
    condition = length(distinct([
      for w in values(var.workloads) : w.vm_id
    ])) == length(var.workloads)

    error_message = "Workload VM IDs must be unique."
  }

  validation {
    condition = length(distinct([
      for w in values(var.workloads) : split("/", w.ipv4)[0]
    ])) == length(var.workloads)

    error_message = "Workload IP addresses must be unique."
  }

  validation {
    condition = alltrue([
      for w in values(var.workloads) :
      contains([20, 30], w.vlan_id)
    ])

    error_message = "Workload VLAN must be 20 or 30."
  }
}

variable "ssh_public_key_path" {
  description = "Path to the workload SSH public key"
  type        = string
}


variable "opnsense_endpoint" {
  description = "OPNsense API endpoint"
  type        = string
}
