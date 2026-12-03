terraform {
  required_version = ">= 1.3"

  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = "~> 0.48"
    }

    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 5.29"
    }
  }
}

provider "proxmox" {
  endpoint  = var.proxmox_api_url
  api_token = "${var.proxmox_token_id}=${var.proxmox_token_secret}"
  insecure  = true
}

provider "cloudflare" {
  # Placeholder evita erro de configuração quando o túnel não é usado.
  api_token = var.cloudflare_enable ? var.cloudflare_api_token : "0000000000000000000000000000000000000000"
}

module "cloudflare_tunnel" {
  source = "../modules/cloudflare-tunnel"
  count  = var.cloudflare_enable ? 1 : 0

  account_id  = var.cloudflare_account_id
  zone_id     = var.cloudflare_zone_id
  domain      = var.cloudflare_domain
  tunnel_name = "${var.proxmox_vm_name}-tunnel"
}

module "cloud_init" {
  source = "../modules/cloud-init"

  ssh_public_key          = var.ssh_public_key
  os_user                 = var.proxmox_vm_user
  cloud_name              = "Proxmox"
  user_password           = var.user_password
  cloudflare_enable       = var.cloudflare_enable
  cloudflare_tunnel_token = try(module.cloudflare_tunnel[0].tunnel_token, "")
}

resource "proxmox_virtual_environment_file" "cloud_config" {
  content_type = "snippets"
  datastore_id = var.proxmox_snippets_datastore
  node_name    = var.proxmox_node

  source_raw {
    data      = module.cloud_init.rendered
    file_name = "cloud-init-${var.proxmox_vm_name}.yaml"
  }
}

resource "proxmox_virtual_environment_vm" "servidor" {
  name      = var.proxmox_vm_name
  node_name = var.proxmox_node
  vm_id     = var.proxmox_vm_id

  clone {
    vm_id = var.proxmox_template_id
  }

  cpu {
    cores = 2
  }

  memory {
    dedicated = 2048
  }

  initialization {
    ip_config {
      ipv4 {
        address = "dhcp"
      }
    }

    user_data_file_id = proxmox_virtual_environment_file.cloud_config.id
  }
}

output "vm_id" {
  description = "ID da VM criada"
  value       = proxmox_virtual_environment_vm.servidor.vm_id
}

output "vm_name" {
  description = "Nome da VM criada"
  value       = proxmox_virtual_environment_vm.servidor.name
}

output "cloudflare_urls" {
  description = "URLs publicadas pelo túnel Cloudflare (quando habilitado)"
  value       = try(module.cloudflare_tunnel[0].urls, {})
}
