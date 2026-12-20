resource "proxmox_virtual_environment_vm" "workloads" {
  for_each  = var.workloads
  name      = each.value.name
  node_name = each.value.node_name
  vm_id     = each.value.vm_id
  pool_id   = each.value.pool_id

  description = "Managed by Terraform"
  started     = each.value.started
  on_boot     = false

  lifecycle {
    ignore_changes = [startup]
  }

  clone {
    vm_id = each.value.template_id
    full  = false
  }

  cpu {
    cores = each.value.cores
  }

  memory {
    dedicated = each.value.memory
  }

  agent {
    enabled = true
  }

  network_device {
    bridge  = each.value.bridge
    model   = "virtio"
    vlan_id = each.value.vlan_id
  }

  initialization {
    datastore_id = "local-lvm"

    dns {
      servers = [each.value.gateway]
    }

    ip_config {
      ipv4 {
        address = each.value.ipv4
        gateway = each.value.gateway
      }
    }

    user_account {
      username = "labadmin"
      keys     = [trimspace(file(pathexpand(var.ssh_public_key_path)))]
    }
  }
}

moved {
  from = proxmox_virtual_environment_vm.test
  to   = proxmox_virtual_environment_vm.workloads["services-01"]
}
