resource "proxmox_virtual_environment_vm" "test" {
  name      = var.test_vm.name
  node_name = var.test_vm.node_name
  vm_id     = var.test_vm.vm_id
  pool_id   = var.test_vm.pool_id

  description = "Managed by Terraform"
  started     = var.test_vm.started
  on_boot     = false

  clone {
    vm_id = var.test_vm.template_id
    full  = false
  }

  cpu {
    cores = var.test_vm.cores
  }

  memory {
    dedicated = var.test_vm.memory
  }

  agent {
    enabled = true
  }

  network_device {
    bridge  = var.test_vm.bridge
    model   = "virtio"
    vlan_id = var.test_vm.vlan_id
  }

  initialization {
    datastore_id = "local-lvm"

    dns {
      servers = [var.test_vm.gateway]
    }

    ip_config {
      ipv4 {
        address = var.test_vm.ipv4
        gateway = var.test_vm.gateway
      }
    }

    user_account {
      username = "labadmin"
      keys     = [trimspace(file(pathexpand(var.ssh_public_key_path)))]
    }
  }
}
