resource "opnsense_firewall_alias" "lab_workloads" {
  name        = "LAB_WORKLOADS"
  type        = "host"
  description = "Managed Linux workloads"
  enabled     = true
  stats       = false

  content = distinct(concat(
    [
      "192.168.20.10",
      "192.168.30.10"
    ],
    [
      for workload in values(var.workloads) :
      split("/", workload.ipv4)[0]
    ]
  ))

  lifecycle {
    prevent_destroy = true
  }
}
