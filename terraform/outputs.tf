output "proxmox_nodes" {
  description = "Available Proxmox nodes"
  value       = data.proxmox_virtual_environment_nodes.available.names
}


output "ansible_inventory" {
  description = "Ansible inventory for managed workloads"

  value = {
    all = {
      children = {
        for group in toset([
          for workload in values(var.workloads) :
          workload.group
          ]) : group => {
          hosts = {
            for key, vm in proxmox_virtual_environment_vm.workloads :
            vm.name => {
              ansible_host = split("/", var.workloads[key].ipv4)[0]
              ansible_user = "labadmin"
            } if var.workloads[key].group == group
          }
        }
      }
    }
  }
}
