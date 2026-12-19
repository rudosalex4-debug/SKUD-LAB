variable "vm_name" {
  type    = string
  default = "PVE-01"
}

variable "cpu" {
  type    = number
  default = 4
}

variable "ram" {
  type    = number
  default = 9216
}

variable "disk_size" {
  type    = number
  default = 81920
}

variable "management_network" {
  type    = string
  default = "VMnet2"
}

variable "wan_network" {
  type    = string
  default = "VMnet8"
}

variable "installer_wait" {
  type    = string
  default = "120s"
}

variable "key_path" {
  type = string
}

variable "password_hash" {
  type      = string
  sensitive = true
}
