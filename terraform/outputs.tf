output "proxmox_nodes" {
  description = "Available Proxmox nodes"
  value       = data.proxmox_virtual_environment_nodes.available.names
}
output "ansible_inventory" {
  description = "Ansible inventory for managed workloads"

  value = {
    all = {
      children = {
        services = {
          hosts = {
            (proxmox_virtual_environment_vm.test.name) = {
              ansible_host = split("/", var.test_vm.ipv4)[0]
              ansible_user = "labadmin"
            }
          }
        }
      }
    }
  }
}
