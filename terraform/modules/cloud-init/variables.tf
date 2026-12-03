variable "ssh_public_key" {
  description = "Chave pública SSH para acesso"
  type        = string
}

variable "os_user" {
  description = "Usuário padrão do sistema"
  type        = string
  default     = "ubuntu"
}

variable "cloud_name" {
  description = "Nome da cloud (usado na mensagem final do cloud-init)"
  type        = string
  default     = ""
}

variable "user_password" {
  description = "Senha do usuário padrão do sistema"
  type        = string
  default     = ""
  sensitive   = true
}

variable "cloudflare_enable" {
  description = "Instala o cloudflared e conecta o servidor ao túnel Cloudflare"
  type        = bool
  default     = false
}

variable "cloudflare_tunnel_token" {
  description = "Token do túnel Cloudflare usado pelo cloudflared"
  type        = string
  default     = ""
  sensitive   = true
}