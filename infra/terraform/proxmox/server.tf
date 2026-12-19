variable "server_enabled" {
  type    = bool
  default = false
}

resource "proxmox_virtual_environment_vm" "server" {
  count     = var.server_enabled ? 1 : 0
  name      = "access-01"
  node_name = local.node
  vm_id     = 120
  started   = true
  on_boot   = true

  depends_on = [proxmox_virtual_environment_vm.firewall]

  cpu {
    cores = 2
    type  = "host"
  }

  memory {
    dedicated = 3072
  }

  operating_system {
    type = "l26"
  }

  disk {
    interface    = "scsi0"
    datastore_id = "local-lvm"
    import_from  = "local:import/skud-debian.qcow2"
    size         = 24
  }

  boot_order = ["scsi0"]
  serial_device {}

  network_device {
    bridge      = "vmbr2"
    model       = "virtio"
    mac_address = "02:50:10:01:20:00"
  }

  initialization {
    datastore_id = "local-lvm"
    upgrade      = false

    dns {
      servers = ["10.50.10.1"]
    }

    ip_config {
      ipv4 {
        address = "10.50.10.10/24"
        gateway = "10.50.10.1"
      }
    }

    user_account {
      username = "debian"
      keys     = [trimspace(file("${path.module}/../../../.local/skud-debian.pub"))]
    }
  }

  startup {
    order = "2"
  }

  lifecycle {
    prevent_destroy = true
  }
}
