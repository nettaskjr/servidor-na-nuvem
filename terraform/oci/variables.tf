variable "oci_tenancy_ocid" {
  description = "Tenancy OCID"
  type        = string
}

variable "oci_user_ocid" {
  description = "User OCID"
  type        = string
}

variable "oci_fingerprint" {
  description = "Fingerprint da chave de API"
  type        = string
}

variable "oci_private_key_path" {
  description = "Caminho da chave privada PEM"
  type        = string
  sensitive   = true
}

variable "oci_region" {
  description = "Região da OCI"
  type        = string
  default     = "us-ashburn-1"
}

variable "oci_compartment_ocid" {
  description = "Compartment OCID"
  type        = string
}

variable "oci_shape" {
  description = "Shape da instância"
  type        = string
  default     = "VM.Standard.E2.1.Micro"
}

variable "oci_ocpus" {
  description = "OCPUs (shapes flexíveis). Deixe 0 para shapes não-flexíveis"
  type        = number
  default     = 0
}

variable "oci_memory_in_gbs" {
  description = "Memória em GB (shapes flexíveis). Deixe 0 para shapes não-flexíveis"
  type        = number
  default     = 0
}

variable "oci_disk_size" {
  description = "Tamanho do disco inicial em GB"
  type        = number
  default     = 50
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
  description = "Senha do usuário padrão (para Cockpit/Console)"
  type        = string
  sensitive   = true
  default     = ""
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

# Opção para abrir portas arbitrárias na Security List do subnet
# Habilite definindo `oci_open_port_enable = true` em terraform.tfvars
variable "oci_open_port_enable" {
  description = "Habilita abertura de portas customizadas na Security List do subnet"
  type        = bool
  default     = true
}

variable "oci_open_port_numbers" {
  description = "Vetor com números de portas a abrir quando `oci_open_port_enable` for true"
  type        = list(number)
  default     = [22]
}

variable "oci_open_port_cidr" {
  description = "CIDR fonte permitido para as portas abertas (ex: 0.0.0.0/0)"
  type        = string
  default     = "0.0.0.0/0"
}
