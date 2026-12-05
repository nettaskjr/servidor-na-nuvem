#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TERRAFORM_DIR="${ROOT_DIR}/terraform"

COR_CYAN='\033[0;36m'
COR_VERDE='\033[0;32m'
COR_AMARELA='\033[0;33m'
COR_VERMELHA='\033[0;31m'
COR_RESET='\033[0m'

info()  { printf "${COR_CYAN}%s${COR_RESET}\n" "$*"; }
ok()    { printf "${COR_VERDE}%s${COR_RESET}\n" "$*"; }
warn()  { printf "${COR_AMARELA}%s${COR_RESET}\n" "$*"; }
erro()  { printf "${COR_VERMELHA}%s${COR_RESET}\n" "$*" >&2; }

# Pede uma informação e guarda na variável informada ($2).
# ask "Pergunta" NOME_VARIÁVEL [valor_padrão]
ask() {
  local pergunta="$1" var="$2" padrao="${3:-}"
  local extra=""
  if [[ -n "$padrao" ]]; then
    extra=" [${padrao}]"
  fi
  printf "${COR_AMARELA}?${COR_RESET} %s%s: " "$pergunta" "$extra"
  local resp
  read -r resp
  if [[ -z "$resp" && -n "$padrao" ]]; then
    resp="$padrao"
  fi
  printf -v "$var" '%s' "$resp"
}

# Pede um segredo (senha/token) sem exibir o valor digitado.
ask_secret() {
  local pergunta="$1" var="$2"
  printf "${COR_AMARELA}?${COR_RESET} %s: " "$pergunta"
  local resp
  read -rs resp
  printf "\n"
  printf -v "$var" '%s' "$resp"
}

# Pede um caminho de arquivo e valida imediatamente após a resposta.
# Repete a pergunta até 3 vezes; se o arquivo não existir nas três,
# encerra informando que o .tfvars não foi criado por causa desse erro.
# ask_path "Pergunta" NOME_VARIAVEL [valor_padrao]
ask_path() {
  local pergunta="$1" var="$2" padrao="${3:-}"
  local tentativa=0
  while (( tentativa < 3 )); do
    tentativa=$((tentativa + 1))
    ask "$pergunta" "$var" "$padrao"
    local caminho="${!var}"
    if [[ -f "$caminho" ]]; then
      return 0
    fi
    erro "Caminho inválido (arquivo não encontrado): $caminho"
    if (( tentativa < 3 )); then
      warn "Tentativa ${tentativa}/3. Informe novamente."
    fi
  done
  erro "Limite de 3 tentativas atingido para: ${pergunta}"
  erro "O arquivo .tfvars não foi criado devido ao erro nesta informação."
  exit 1
}

# Escapa valores para uso dentro de strings HCL.
hcl_escape() {
  local s="$1"
  s="${s//\\/\\\\}"
  s="${s//\"/\\\"}"
  printf '%s' "$s"
}

# Pede o caminho da chave pública SSH (comum a todas as clouds).
# Valida imediatamente, com até 3 tentativas.
ask_ssh_key() {
  local chave
  ask_path "Caminho da chave pública SSH" chave "${HOME}/.ssh/id_rsa.pub"
  SSH_PUBLIC_KEY="$(<"$chave")"
}

# Pergunta se o cloudflared deve ser instalado junto com o servidor.
# Quando habilitado, nenhuma porta precisa ser aberta: o acesso ao Cockpit
# e aos serviços publicados ocorre pelo túnel Cloudflare.
# ask_cloudflare [usuario_do_cockpit]
ask_cloudflare() {
  local usuario="${1:-ubuntu}"

  ask "Instalar o cloudflared e criar o túnel Cloudflare junto com o servidor (S/n)" CLOUDFLARE "N"

  if [[ "$CLOUDFLARE" =~ ^[Ss]$ ]]; then
    CLOUDFLARE_ENABLE_BOOL=true
    warn "Com o cloudflared habilitado, NÃO é necessário abrir portas no servidor (ex.: 22)."
    warn "O acesso será feito pelo túnel Cloudflare, inclusive ao Cockpit."

    ask_secret "Cloudflare API Token" CF_API_TOKEN
    ask "Cloudflare Account ID" CF_ACCOUNT_ID
    ask "Cloudflare Zone ID" CF_ZONE_ID
    ask "Domínio base gerenciado na Cloudflare (ex.: dominio.com.br)" CF_DOMAIN

    CF_DOMAIN="${CF_DOMAIN#http://}"
    CF_DOMAIN="${CF_DOMAIN#https://}"
    CF_DOMAIN="${CF_DOMAIN%%/*}"
    CF_DOMAIN="${CF_DOMAIN#\*.}"
    CF_DOMAIN="${CF_DOMAIN%.}"

    if [[ -z "$CF_API_TOKEN" || -z "$CF_ACCOUNT_ID" || -z "$CF_ZONE_ID" || "$CF_DOMAIN" != *.* ]]; then
      erro "Cloudflare API Token, Account ID, Zone ID e domínio (ex.: dominio.com.br) são obrigatórios para criar o túnel."
      exit 1
    fi

    ask_secret "Senha do usuário ${usuario} para acesso ao Cockpit via túnel" USER_PASSWORD

    info "Rotas que serão criadas no túnel:"
    info "  https://coolify.${CF_DOMAIN}          -> http://localhost:8000 (painel do Coolify)"
    info "  https://coolify-realtime.${CF_DOMAIN} -> http://localhost:6001 (notificações em tempo real)"
    info "  https://cockpit.${CF_DOMAIN}          -> https://localhost:9090 (terminal/Cockpit, sem porta 22)"
    info "  https://*.${CF_DOMAIN}                -> http://localhost:80   (aplicações via Traefik)"
  else
    CLOUDFLARE_ENABLE_BOOL=false
    CF_API_TOKEN=""
    CF_ACCOUNT_ID=""
    CF_ZONE_ID=""
    CF_DOMAIN=""
    USER_PASSWORD=""
  fi
}

# Gera as linhas do terraform.tfvars relacionadas ao túnel Cloudflare.
cloudflare_tfvars() {
  printf 'cloudflare_enable     = %s\n' "$CLOUDFLARE_ENABLE_BOOL"
  printf 'cloudflare_api_token  = "%s"\n' "$(hcl_escape "$CF_API_TOKEN")"
  printf 'cloudflare_account_id = "%s"\n' "$(hcl_escape "$CF_ACCOUNT_ID")"
  printf 'cloudflare_zone_id    = "%s"\n' "$(hcl_escape "$CF_ZONE_ID")"
  printf 'cloudflare_domain     = "%s"\n' "$(hcl_escape "$CF_DOMAIN")"
}

# Pergunta as portas quando o túnel Cloudflare NÃO é usado.
# ask_ports "Security Group" "22,80"
ask_ports() {
  local recurso="$1" padrao_portas="${2:-22,80}"

  ask "Habilitar abertura de portas customizadas no ${recurso} (S/n)" ABRIR_PORTAS "S"
  ask "Portas a abrir (separadas por vírgula)" PORTAS "$padrao_portas"
  ask "CIDR de origem permitido para as portas" PORTAS_CIDR "0.0.0.0/0"

  ABRIR_PORTAS_BOOL=false
  if [[ "$ABRIR_PORTAS" =~ ^[Ss]$ ]]; then
    ABRIR_PORTAS_BOOL=true
  fi
  PORTAS_LIMPA="${PORTAS// /}"
  PORTAS_HCL="[${PORTAS_LIMPA//,/, }]"
}

# Mantém as portas fechadas quando o acesso será feito só pelo túnel.
disable_ports() {
  ABRIR_PORTAS_BOOL=false
  PORTAS_HCL="[]"
  PORTAS_CIDR="0.0.0.0/0"
}

# Garante que o diretório do provider existe e sobrescreve o tfvars.
prepare_dir() {
  local cloud="$1"
  local dir="${TERRAFORM_DIR}/${cloud}"
  mkdir -p "$dir"
  echo "$dir"
}

run_terraform() {
  local cloud="$1"
  local dir="${TERRAFORM_DIR}/${cloud}"
  info "Executando Terraform em ${dir}"
  ( cd "$dir"
    terraform init
    terraform validate
    terraform plan -out=tfplan
    ask "Aplicar as mudanças agora (S/n)" APLICAR "S"
    if [[ "$APLICAR" =~ ^[Ss]$ ]]; then
      terraform apply tfplan
    else
      warn "Plano gerado mas não aplicado. Execute: terraform apply ${dir}/tfplan"
    fi
  )
}

# Verifica se o terraform.tfvars da cloud já existe. Se existir, pergunta
# se o usuário quer usá-lo (inicia criação/atualização) ou gerar um novo
# (remove o arquivo e refaz as perguntas).
# Retorna 0 = usar existente | 1 = gerar novo.
check_existing_tfvars() {
  local cloud="$1"
  local tfvars="${TERRAFORM_DIR}/${cloud}/terraform.tfvars"

  if [[ -f "$tfvars" ]]; then
    warn "Já existe um arquivo de configuração: ${tfvars}"
    ask "Deseja usá-lo (S) ou gerar um novo (N)" USAR_EXISTENTE "S"
    case "$USAR_EXISTENTE" in
      [Ss])
        ok "Usando configuração existente."
        return 0
        ;;
      [Nn])
        rm -f "$tfvars"
        warn "Arquivo removido. Gerando nova configuração."
        return 1
        ;;
      *)
        erro "Opção inválida (${USAR_EXISTENTE}). Gerando nova configuração."
        rm -f "$tfvars"
        return 1
        ;;
    esac
  fi

  return 1
}

setup_aws() {
  info "=== AWS ==="
  if check_existing_tfvars aws; then
    run_terraform aws
    return
  fi

  local dir
  dir="$(prepare_dir aws)"

  ask_secret "AWS Access Key ID" AK
  ask_secret "AWS Secret Access Key" SK
  ask "Região" REGIAO "us-east-1"
  ask "Tipo de instância" TIPO "t3.micro"
  ask "Tamanho do disco inicial em GB" DISCO "50"
  ask "Nome do servidor" NOME "servidor-basico"
  ask_cloudflare "ubuntu"
  if [[ "$CLOUDFLARE_ENABLE_BOOL" == true ]]; then
    disable_ports
  else
    ask_ports "Security Group" "22,80"
  fi
  ask "ID da AMI (vazio = Ubuntu 22.04 LTS)" AMI ""
  ask_ssh_key

  cat > "${dir}/terraform.tfvars" <<EOF
# Credenciais AWS (não versionar este arquivo)
aws_access_key        = "$(hcl_escape "$AK")"
aws_secret_key        = "$(hcl_escape "$SK")"
aws_region            = "$(hcl_escape "$REGIAO")"
aws_instance_type     = "$(hcl_escape "$TIPO")"
aws_disk_size         = $(hcl_escape "$DISCO")
aws_ami_id            = "$(hcl_escape "$AMI")"
aws_open_port_enable  = $ABRIR_PORTAS_BOOL
aws_open_port_numbers = $PORTAS_HCL
aws_open_port_cidr    = "$(hcl_escape "$PORTAS_CIDR")"
server_name           = "$(hcl_escape "$NOME")"
$(cloudflare_tfvars)
ssh_public_key        = "$(hcl_escape "$SSH_PUBLIC_KEY")"
user_password         = "$(hcl_escape "$USER_PASSWORD")"
EOF
  ok "terraform.tfvars gerado em ${dir}"
  run_terraform aws
}

setup_gcp() {
  info "=== GCP ==="
  if check_existing_tfvars gcp; then
    run_terraform gcp
    return
  fi

  local dir
  dir="$(prepare_dir gcp)"

  ask "ID do Projeto (project_id)" PROJETO
  ask_path "Caminho do arquivo de credenciais (service account .json)" CRED "${HOME}/.config/gcloud/application_default_credentials.json"
  ask "Região" REGIAO "us-central1"
  ask "Zona" ZONA "us-central1-a"
  ask "Tipo de máquina" TIPO "e2-micro"
  ask "Tamanho do disco inicial em GB" DISCO "50"
  ask "Nome do servidor" NOME "servidor-basico"
  ask_cloudflare "ubuntu"
  if [[ "$CLOUDFLARE_ENABLE_BOOL" == true ]]; then
    disable_ports
  else
    ask_ports "firewall" "22,80"
  fi
  ask_ssh_key

  cat > "${dir}/terraform.tfvars" <<EOF
# Credenciais GCP (não versionar este arquivo)
gcp_project_id        = "$(hcl_escape "$PROJETO")"
gcp_credentials_file  = "$(hcl_escape "$CRED")"
gcp_region            = "$(hcl_escape "$REGIAO")"
gcp_zone              = "$(hcl_escape "$ZONA")"
gcp_machine_type      = "$(hcl_escape "$TIPO")"
gcp_disk_size         = $(hcl_escape "$DISCO")
gcp_open_port_enable  = $ABRIR_PORTAS_BOOL
gcp_open_port_numbers = $PORTAS_HCL
gcp_open_port_cidr    = "$(hcl_escape "$PORTAS_CIDR")"
server_name           = "$(hcl_escape "$NOME")"
$(cloudflare_tfvars)
ssh_public_key        = "$(hcl_escape "$SSH_PUBLIC_KEY")"
user_password         = "$(hcl_escape "$USER_PASSWORD")"
EOF
  ok "terraform.tfvars gerado em ${dir}"
  run_terraform gcp
}

setup_azure() {
  info "=== Azure ==="
  if check_existing_tfvars azure; then
    run_terraform azure
    return
  fi

  local dir
  dir="$(prepare_dir azure)"

  ask_secret "Subscription ID" SUB
  ask_secret "Tenant ID" TENANT
  ask_secret "Client ID (App ID)" CLIENT
  ask_secret "Client Secret" SECRET
  ask "Localização (location)" LOC "eastus"
  ask "Tamanho da VM" TAM "Standard_B1s"
  ask "Tamanho do disco inicial em GB" DISCO "50"
  ask "Nome do servidor" NOME "servidor-basico"
  ask_cloudflare "azureuser"
  if [[ "$CLOUDFLARE_ENABLE_BOOL" == true ]]; then
    disable_ports
  else
    ask_ports "Network Security Group" "22,80"
  fi
  ask_ssh_key

  cat > "${dir}/terraform.tfvars" <<EOF
# Credenciais Azure (não versionar este arquivo)
azure_subscription_id   = "$(hcl_escape "$SUB")"
azure_tenant_id         = "$(hcl_escape "$TENANT")"
azure_client_id         = "$(hcl_escape "$CLIENT")"
azure_client_secret     = "$(hcl_escape "$SECRET")"
azure_location          = "$(hcl_escape "$LOC")"
azure_vm_size           = "$(hcl_escape "$TAM")"
azure_disk_size         = $(hcl_escape "$DISCO")
azure_open_port_enable  = $ABRIR_PORTAS_BOOL
azure_open_port_numbers = $PORTAS_HCL
azure_open_port_cidr    = "$(hcl_escape "$PORTAS_CIDR")"
server_name             = "$(hcl_escape "$NOME")"
$(cloudflare_tfvars)
ssh_public_key          = "$(hcl_escape "$SSH_PUBLIC_KEY")"
user_password           = "$(hcl_escape "$USER_PASSWORD")"
EOF
  ok "terraform.tfvars gerado em ${dir}"
  run_terraform azure
}

setup_oci() {
  info "=== Oracle Cloud (OCI) ==="
  if check_existing_tfvars oci; then
    run_terraform oci
    return
  fi

  local dir
  dir="$(prepare_dir oci)"

  ask "Tenancy OCID" TENANCY
  ask "User OCID" USER_OCID
  ask "Fingerprint" FINGERPRINT
  ask_path "Caminho da chave privada (PEM)" PRIVKEY "${HOME}/.oci/oci_api_key.pem"
  ask "Região" REGIAO "sa-saopaulo-1"
  ask "Compartment OCID" COMPARTMENT
  ask "Shape da instância" SHAPE "VM.Standard.A1.Flex"
  ask "OCPUs (0 = shape não-flexível)" OCPUS "2"
  ask "Memória em GB (0 = shape não-flexível)" MEMORIA "12"
  ask "Tamanho do disco inicial em GB" DISCO "50"
  ask "Nome do servidor" NOME "servidor"
  ask_cloudflare "ubuntu"
  if [[ "$CLOUDFLARE_ENABLE_BOOL" == true ]]; then
    disable_ports
  else
    ask_ports "Security List" "22"
  fi
  ask_ssh_key
  if [[ "$CLOUDFLARE_ENABLE_BOOL" != true ]]; then
    ask_secret "Senha para acesso ao Cockpit/Console" USER_PASSWORD
  fi

  USER_PASSWORD_HCL="$(hcl_escape "$USER_PASSWORD")"

  cat > "${dir}/terraform.tfvars" <<EOF
# Credenciais OCI (não versionar este arquivo)
oci_tenancy_ocid      = "$(hcl_escape "$TENANCY")"
oci_user_ocid         = "$(hcl_escape "$USER_OCID")"
oci_fingerprint       = "$(hcl_escape "$FINGERPRINT")"
oci_private_key_path  = "$(hcl_escape "$PRIVKEY")"
oci_region            = "$(hcl_escape "$REGIAO")"
oci_compartment_ocid  = "$(hcl_escape "$COMPARTMENT")"
oci_shape             = "$(hcl_escape "$SHAPE")"
oci_ocpus             = $(hcl_escape "$OCPUS")
oci_memory_in_gbs     = $(hcl_escape "$MEMORIA")
oci_disk_size         = $(hcl_escape "$DISCO")
oci_open_port_enable  = $ABRIR_PORTAS_BOOL
oci_open_port_numbers = $PORTAS_HCL
oci_open_port_cidr    = "$(hcl_escape "$PORTAS_CIDR")"
server_name           = "$(hcl_escape "$NOME")"
$(cloudflare_tfvars)
ssh_public_key        = "$(hcl_escape "$SSH_PUBLIC_KEY")"
user_password         = "$USER_PASSWORD_HCL"
EOF
  ok "terraform.tfvars gerado em ${dir}"
  run_terraform oci
}

setup_proxmox() {
  info "=== Proxmox VE ==="
  if check_existing_tfvars proxmox; then
    run_terraform proxmox
    return
  fi

  local dir
  dir="$(prepare_dir proxmox)"

  ask "URL da API (ex.: https://pve.exemplo.com:8006/api2/json)" URL
  ask "Token ID (ex.: terraform@pve!token)" TOKEN_ID
  ask_secret "Token Secret" TOKEN_SECRET
  ask "Nome do node (ex.: pve)" NODE
  ask "VM ID (numérico)" VM_ID "100"
  ask "Template a clonar (VM ID do template com cloud-init)" TEMPLATE_ID "9000"
  ask "Nome do servidor" NOME "servidor-basico"
  ask "Usuário SSH dentro da VM" VM_USER "ubuntu"
  ask_cloudflare "$VM_USER"
  ask_ssh_key

  cat > "${dir}/terraform.tfvars" <<EOF
# Credenciais Proxmox (não versionar este arquivo)
proxmox_api_url         = "$(hcl_escape "$URL")"
proxmox_token_id        = "$(hcl_escape "$TOKEN_ID")"
proxmox_token_secret    = "$(hcl_escape "$TOKEN_SECRET")"
proxmox_node            = "$(hcl_escape "$NODE")"
proxmox_vm_id           = $(hcl_escape "$VM_ID")
proxmox_template_id     = $(hcl_escape "$TEMPLATE_ID")
proxmox_vm_name         = "$(hcl_escape "$NOME")"
proxmox_vm_user         = "$(hcl_escape "$VM_USER")"
$(cloudflare_tfvars)
ssh_public_key          = "$(hcl_escape "$SSH_PUBLIC_KEY")"
user_password           = "$(hcl_escape "$USER_PASSWORD")"
EOF
  ok "terraform.tfvars gerado em ${dir}"
  run_terraform proxmox
}

menu() {
  clear 2>/dev/null || true
  info "=============================================="
  info "  CRIAÇÃO DE SERVIDOR BÁSICO NA NUVEM"
  info "=============================================="
  echo
  echo "  1) AWS (Amazon Web Services)"
  echo "  2) GCP (Google Cloud Platform)"
  echo "  3) Azure (Microsoft)"
  echo "  4) OCI (Oracle Cloud Infrastructure)"
  echo "  5) Proxmox VE (on-premise)"
  echo "  0) Sair"
  echo
  ask "Selecione a cloud desejada" OPCAO
  echo
  case "$OPCAO" in
    1) setup_aws ;;
    2) setup_gcp ;;
    3) setup_azure ;;
    4) setup_oci ;;
    5) setup_proxmox ;;
    0) info "Saindo."; exit 0 ;;
    *) erro "Opção inválida: $OPCAO"; exit 1 ;;
  esac
}

if ! command -v terraform >/dev/null 2>&1; then
  erro "terraform não encontrado no PATH. Instale antes de continuar."
  exit 1
fi

menu