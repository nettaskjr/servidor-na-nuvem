variable "account_id" {
  description = "ID da conta Cloudflare"
  type        = string
}

variable "zone_id" {
  description = "ID da zona (domínio) na Cloudflare"
  type        = string
}

variable "domain" {
  description = "Domínio base gerenciado na Cloudflare (ex.: dominio.com.br)"
  type        = string
}

variable "tunnel_name" {
  description = "Nome do túnel Cloudflare"
  type        = string
}
