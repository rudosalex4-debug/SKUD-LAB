packer {
  required_plugins {
    vmware = {
      version = "~> 2"
      source  = "github.com/vmware/vmware"
    }
  }
}