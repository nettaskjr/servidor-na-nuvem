terraform {
  required_version = ">= 1.3"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }

    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 5.29"
    }
  }
}

provider "azurerm" {
  features {}

  subscription_id = var.azure_subscription_id
  tenant_id       = var.azure_tenant_id
  client_id       = var.azure_client_id
  client_secret   = var.azure_client_secret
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
  tunnel_name = "${var.server_name}-tunnel"
}

module "cloud_init" {
  source = "../modules/cloud-init"

  ssh_public_key          = var.ssh_public_key
  os_user                 = "azureuser"
  cloud_name              = "Azure"
  user_password           = var.user_password
  cloudflare_enable       = var.cloudflare_enable
  cloudflare_tunnel_token = try(module.cloudflare_tunnel[0].tunnel_token, "")
}

resource "azurerm_resource_group" "rg" {
  name     = "${var.server_name}-rg"
  location = var.azure_location
}

resource "azurerm_virtual_network" "vnet" {
  name                = "${var.server_name}-vnet"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  address_space       = ["10.0.0.0/16"]
}

resource "azurerm_subnet" "subnet" {
  name                 = "${var.server_name}-subnet"
  resource_group_name  = azurerm_resource_group.rg.name
  virtual_network_name = azurerm_virtual_network.vnet.name
  address_prefixes     = ["10.0.1.0/24"]
}

resource "azurerm_public_ip" "pip" {
  name                = "${var.server_name}-pip"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  allocation_method   = "Dynamic"
}

resource "azurerm_network_security_group" "nsg" {
  name                = "${var.server_name}-nsg"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name

  dynamic "security_rule" {
    for_each = var.azure_open_port_enable ? var.azure_open_port_numbers : []
    content {
      name                       = "allow-port-${security_rule.value}"
      priority                   = 100 + security_rule.index
      direction                  = "Inbound"
      access                     = "Allow"
      protocol                   = "Tcp"
      source_port_range          = "*"
      destination_port_range     = tostring(security_rule.value)
      source_address_prefix      = var.azure_open_port_cidr
      destination_address_prefix = "*"
    }
  }
}

resource "azurerm_network_interface" "nic" {
  name                = "${var.server_name}-nic"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name

  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.subnet.id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = azurerm_public_ip.pip.id
  }
}

resource "azurerm_network_interface_security_group_association" "nic_nsg" {
  network_interface_id      = azurerm_network_interface.nic.id
  network_security_group_id = azurerm_network_security_group.nsg.id
}

resource "azurerm_linux_virtual_machine" "servidor" {
  name                = var.server_name
  resource_group_name = azurerm_resource_group.rg.name
  location            = azurerm_resource_group.rg.location
  size                = var.azure_vm_size

  admin_username = "azureuser"

  custom_data = base64encode(module.cloud_init.rendered)

  network_interface_ids = [
    azurerm_network_interface.nic.id
  ]

  admin_ssh_key {
    username   = "azureuser"
    public_key = var.ssh_public_key
  }

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
    disk_size_gb         = var.azure_disk_size
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "0001-com-ubuntu-server-jammy"
    sku       = "22_04-lts-gen2"
    version   = "latest"
  }
}

output "public_ip" {
  description = "IP público do servidor"
  value       = azurerm_public_ip.pip.ip_address
}

output "ssh_command" {
  description = "Comando para acessar via SSH"
  value       = "ssh -i ~/.ssh/id_rsa azureuser@${azurerm_public_ip.pip.ip_address}"
}

output "cloud_init_log_command" {
  description = "Comando para acompanhar a saída do cloud-init em tempo real"
  value       = "sudo tail -f /var/log/cloud-init-output.log"
}

output "cloudflare_urls" {
  description = "URLs publicadas pelo túnel Cloudflare (quando habilitado)"
  value       = try(module.cloudflare_tunnel[0].urls, {})
}
