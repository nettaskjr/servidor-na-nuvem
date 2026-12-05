variable "aws_access_key" {
  description = "AWS Access Key ID"
  type        = string
  sensitive   = true
}

variable "aws_secret_key" {
  description = "AWS Secret Access Key"
  type        = string
  sensitive   = true
}

variable "aws_region" {
  description = "Região da AWS"
  type        = string
  default     = "us-east-1"
}

variable "aws_instance_type" {
  description = "Tipo da instância EC2"
  type        = string
  default     = "t3.micro"
}

variable "aws_ami_id" {
  description = "ID da AMI (vazio = usa Ubuntu 22.04 LTS da região)"
  type        = string
  default     = ""
}

variable "aws_disk_size" {
  description = "Tamanho do disco inicial em GB"
  type        = number
  default     = 50
}

variable "aws_open_port_enable" {
  description = "Habilita a abertura das portas customizadas no Security Group"
  type        = bool
  default     = true
}

variable "aws_open_port_numbers" {
  description = "Portas TCP a liberar quando `aws_open_port_enable` for true"
  type        = list(number)
  default     = [22, 80]
}

variable "aws_open_port_cidr" {
  description = "CIDR de origem permitido para as portas liberadas"
  type        = string
  default     = "0.0.0.0/0"
}

variable "server_name" {
  description = "Nome do servidor"
  type        = string
  default     = "servidor-basico"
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
