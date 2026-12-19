resource "proxmox_virtual_environment_vm" "firewall" {
  name      = "fw-01"
  node_name = local.node
  vm_id     = 110
  started   = true
  on_boot   = true

  cpu {
    cores = 2
    type  = "host"
  }

  memory {
    dedicated = 3072
  }

  operating_system {
    type = "other"
  }

  disk {
    interface    = "scsi0"
    datastore_id = "local-lvm"
    import_from  = "local:import/skud-opnsense.qcow2"
    size         = 12
  }

  boot_order = ["scsi0"]

  serial_device {}

  vga {
    type = "serial0"
  }

  network_device {
    bridge      = "vmbr0"
    model       = "virtio"
    mac_address = "02:50:10:01:10:00"
  }

  network_device {
    bridge      = "vmbr1"
    model       = "virtio"
    mac_address = "02:50:10:01:10:01"
  }

  network_device {
    bridge      = "vmbr2"
    model       = "virtio"
    mac_address = "02:50:10:01:10:02"
  }

  startup {
    order    = "1"
    up_delay = "60"
  }

  lifecycle {
    prevent_destroy = true
  }
}
