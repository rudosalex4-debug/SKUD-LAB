locals {
  iso      = abspath("${path.root}/../../images/proxmox-ve_9.3-1.iso")
  vm_dir   = abspath("${path.root}/../../vms/${var.vm_name}")
  mgmt_ip  = "192.168.100.10"
  mgmt_mac = "00:50:56:23:10:01"
  wan_mac  = "00:50:56:23:10:02"

  answer = templatefile("${path.root}/answer.toml.pkrtpl", {
    ip            = local.mgmt_ip
    mac           = replace(local.mgmt_mac, ":", "")
    public_key    = trimspace(file("${var.key_path}.pub"))
    password_hash = var.password_hash
  })
}

source "vmware-iso" "pve" {
  vm_name          = var.vm_name
  output_directory = local.vm_dir
  guest_os_type    = "debian12-64"
  firmware         = "bios"
  cpus             = var.cpu
  cores            = var.cpu
  memory           = var.ram

  disk_size          = var.disk_size
  disk_adapter_type  = "scsi"
  disk_type_id       = "0"
  cdrom_adapter_type = "sata"
  iso_url            = local.iso
  iso_checksum       = "sha256:cc4fc97b9ac3a5712ad5b665195753571923a18e11f5c2ebb113fdc29a50bd36"

  vhv_enabled          = true
  network              = var.management_network
  network_adapter_type = "vmxnet3"

  vmx_data = {
	"ethernet0.connectionType" = "custom"
    "ethernet0.vnet"           = var.management_network
    "bios.bootOrder"           = "hdd,cdrom"
    "ethernet0.addressType"    = "static"
    "ethernet0.address"        = local.mgmt_mac
    "ethernet1.present"        = "TRUE"
    "ethernet1.startConnected" = "TRUE"
    "ethernet1.connectionType" = "custom"
    "ethernet1.vnet"           = var.wan_network
    "ethernet1.virtualDev"     = "vmxnet3"
    "ethernet1.addressType"    = "static"
    "ethernet1.address"        = local.wan_mac
  }

  headless          = false
  vnc_bind_address  = "127.0.0.1"
  boot_wait         = "12s"
  boot_key_interval = "65ms"
  boot_command = [
    "<end><enter><wait2s>",
    "<down><down><down><down><down><enter><wait${var.installer_wait}>",
    "echo ${base64encode(local.answer)} | base64 -d > /run/automatic-installer-answers && exit<enter>"
  ]

  communicator         = "ssh"
  ssh_host             = local.mgmt_ip
  ssh_username         = "root"
  ssh_private_key_file = var.key_path
  ssh_timeout          = "40m"
  shutdown_command     = "systemctl poweroff"
  shutdown_timeout     = "5m"
  skip_compaction      = true
  skip_export          = true
}

build {
  sources = ["source.vmware-iso.pve"]

  provisioner "shell" {
    environment_vars = [
      "MGMT_IP=${local.mgmt_ip}",
      "MGMT_MAC=${local.mgmt_mac}",
      "WAN_MAC=${local.wan_mac}"
    ]
    script = "${path.root}/bridges.sh"
  }
}
