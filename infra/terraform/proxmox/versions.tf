terraform {
  required_version = ">= 1.6"
  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = "0.125.1"
    }
  }
}

variable "api_port" {
  type    = number
  default = 18006
}

provider "proxmox" {
  endpoint = "https://127.0.0.1:${var.api_port}/"
  insecure = true
}

locals {
  node = "pve-01"
}
