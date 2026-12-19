resource "opnsense_firewall_alias" "lab_workloads" {
  name        = "LAB_WORKLOADS"
  type        = "host"
  description = "Managed Linux workloads"
  enabled     = true
  stats       = false

  content = [
    "192.168.20.10",
    "192.168.30.10",
    split("/", var.test_vm.ipv4)[0]
  ]

  lifecycle {
    prevent_destroy = true
  }
}
