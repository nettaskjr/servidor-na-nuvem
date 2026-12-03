variable "proxmox_api_url" {
  description = "URL da API do Proxmox (ex.: https://pve.exemplo.com:8006/api2/json)"
  type        = string
}

variable "proxmox_token_id" {
  description = "Token ID (ex.: terraform@pve!token)"
  type        = string
  sensitive   = true
}

variable "proxmox_token_secret" {
  description = "Token Secret"
  type        = string
  sensitive   = true
}

variable "proxmox_node" {
  description = "Nome do node Proxmox"
  type        = string
}

variable "proxmox_vm_id" {
  description = "ID da VM a ser criada"
  type        = number
  default     = 100
}

variable "proxmox_template_id" {
  description = "ID do template com cloud-init a ser clonado"
  type        = number
  default     = 9000
}

variable "proxmox_snippets_datastore" {
  description = "Datastore com content-type 'Snippets' habilitado (ex.: local)"
  type        = string
  default     = "local"
}

variable "proxmox_vm_name" {
  description = "Nome do servidor"
  type        = string
  default     = "servidor-basico"
}

variable "proxmox_vm_user" {
  description = "Usuário criado via cloud-init"
  type        = string
  default     = "ubuntu"
}

variable "ssh_public_key" {
  description = "Chave pública SSH para acesso"
  type        = string
}

variable "user_password" {
  description = "Senha do usuário padrão do sistema"
  type        = string
  default     = ""
  sensitive   = true
}

variable "cloudflare_enable" {
  description = "Instala o cloudflared e cria o túnel Cloudflare junto com o servidor"
  type        = bool
  default     = false
}

variable "cloudflare_api_token" {
  description = "Cloudflare API Token com permissões de túnel e DNS"
  type        = string
  default     = ""
  sensitive   = true
}

variable "cloudflare_account_id" {
  description = "ID da conta Cloudflare"
  type        = string
  default     = ""
}

variable "cloudflare_zone_id" {
  description = "ID da zona (domínio) na Cloudflare"
  type        = string
  default     = ""
}

variable "cloudflare_domain" {
  description = "Domínio base gerenciado na Cloudflare (ex.: dominio.com.br)"
  type        = string
  default     = ""
}
