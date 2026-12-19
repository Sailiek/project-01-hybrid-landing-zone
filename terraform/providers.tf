provider "proxmox" {
  endpoint = var.proxmox_endpoint
  insecure = false
}
provider "opnsense" {
  uri            = var.opnsense_endpoint
  allow_insecure = false
}
