# Servidor na Nuvem

Projeto didático para **criar um servidor básico (VM) de forma automatizada** em cinco ambientes diferentes usando **Shell Script + Terraform**:

| # | Cloud | Provider Terraform |
|---|-------|--------------------|
| 1 | AWS (Amazon Web Services) | `hashicorp/aws` |
| 2 | GCP (Google Cloud Platform) | `hashicorp/google` |
| 3 | Azure (Microsoft) | `hashicorp/azurerm` |
| 4 | OCI (Oracle Cloud Infrastructure) | `oracle/oci` |
| 5 | Proxmox VE (on-premise) | `bpg/proxmox` |

A ideia é simples: você roda **um único script**, responde algumas perguntas (como qual cloud usar e as credenciais de acesso) e o próprio script gera o arquivo de configuração `terraform.tfvars` e executa o Terraform para provisionar o servidor.

Opcionalmente, o script também pode instalar o **cloudflared** e criar um **túnel Cloudflare** para publicar o Cockpit e os serviços do Coolify **sem abrir portas** no servidor.

---

## Como funciona (visão geral)

O fluxo é dividido em três etapas:

1. **Coleta de dados** — o script `create-server.sh` faz perguntas interativas (cloud, tokens, usuários, senhas, região, etc.).
2. **Geração do `terraform.tfvars`** — as respostas são gravadas em `terraform/<cloud>/terraform.tfvars`, um arquivo que **contém segredos e nunca deve ir para o GitHub**.
3. **Provisionamento** — o script chama o Terraform (`init`, `validate`, `plan` e, após sua confirmação, `apply`) para criar a máquina (e, se solicitado, o túnel Cloudflare).

> **Importante:** cada resposta sensível (senhas, tokens, secrets) é digitada com `read -s`, ou seja, **sem aparecer na tela**. E o `.gitignore` garante que o `terraform.tfvars` e os arquivos de estado não sejam enviados ao repositório.

---

## Pré-requisitos

- **Terraform** instalado (versão >= 1.3)
  - [Download oficial](https://developer.hashicorp.com/terraform/downloads)
  - Testar: `terraform version`
- **Bash** (Linux/macOS; no Windows use WSL ou Git Bash)
- Uma **chave SSH** para acessar o servidor após criado (se não tiver, gere com `ssh-keygen`)
- Uma **conta ativa** na cloud escolhida, com as credenciais prontas (veja a seção "Pré-requisitos por cloud" abaixo).
- **Opcional (Cloudflare Tunnel):** domínio ativo na Cloudflare, API Token com permissões de túnel/DNS, Account ID e Zone ID.

---

## Passo a passo de utilização

### 1. Clone o repositório

```bash
git clone <url-do-repositorio>
cd servidor-na-nuvem
```

### 2. Torne o script executável (se necessário)

```bash
chmod +x create-server.sh
```

### 3. Execute o script

```bash
./create-server.sh
```

### 4. Escolha a cloud

Aparecerá um menu numérico:

```
==============================================
  CRIAÇÃO DE SERVIDOR BÁSICO NA NUVEM
==============================================

  1) AWS (Amazon Web Services)
  2) GCP (Google Cloud Platform)
  3) Azure (Microsoft)
  4) OCI (Oracle Cloud Infrastructure)
  5) Proxmox VE (on-premise)
  0) Sair

? Selecione a cloud desejada:
```

Digite o número correspondente e pressione **Enter**.

> **Arquivo de configuração já existente:** se o `terraform.tfvars` da cloud escolhida já existir, o script avisa e pergunta se você quer **usá-lo** (inicia a criação/atualização do servidor com aquelas credenciais) ou **gerar um novo** (apaga o arquivo e refaz todas as perguntas). Isso vale para todas as clouds. Para habilitar o Cloudflare Tunnel em um `terraform.tfvars` antigo, escolha **gerar um novo**.

### 5. Responda as perguntas da cloud

O script fará perguntas específicas para a cloud escolhida. Exemplo para AWS:

```
? AWS Access Key ID:                    (digitado sem aparecer)
? AWS Secret Access Key:                (digitado sem aparecer)
? Região [us-east-1]:
? Tipo de instância [t3.micro]:
? Tamanho do disco inicial em GB [50]:
? Nome do servidor [servidor-basico]:
? Instalar o cloudflared e criar o túnel Cloudflare junto com o servidor (S/n) [N]:
? Habilitar abertura de portas customizadas no Security Group (S/n) [S]:
? Portas a abrir (separadas por vírgula) [22,80]:
? CIDR de origem permitido para as portas [0.0.0.0/0]:
? ID da AMI (vazio = Ubuntu 22.04 LTS) []:
? Caminho da chave pública SSH [/home/usuario/.ssh/id_rsa.pub]:
```

- Valores entre colchetes são **padrões** (pressione Enter para aceitar).
- Senhas e tokens não aparecem ao digitar (modo seguro).
- **Disco e portas:** cada cloud pergunta o **tamanho do disco inicial** e as **portas a abrir** (veja a seção [Configuração de disco e portas](#configuração-de-disco-e-portas)).
- **Cloudflare Tunnel:** se você responder `S` para o cloudflared, as perguntas de portas **não são feitas** e o servidor sobe **sem nenhuma porta aberta**. Nesse caso serão solicitados o token/IDs da Cloudflare e uma senha para o Cockpit (veja a seção [Túnel Cloudflare (cloudflared)](#túnel-cloudflare-cloudflared)).

### 6. Confirme a aplicação

O script executa o Terraform e, ao final, pergunta:

```
? Aplicar as mudanças agora (S/n):
```

- Digite `S` (ou Enter) para criar o servidor.
- Digite `n` para apenas gerar o plano sem aplicar.

### 7. Acesse o servidor

Ao final, o Terraform exibe o IP público e um comando pronto, por exemplo:

```
public_ip = "54.123.45.67"
ssh_command = "ssh -i ~/.ssh/id_rsa ubuntu@54.123.45.67"
cloud_init_log_command = "sudo tail -f /var/log/cloud-init-output.log"
```

Basta copiar e executar o comando SSH.

Se o **túnel Cloudflare** foi habilitado, o acesso é feito pelas URLs publicadas (não é necessário SSH nem abrir portas):

```
cloudflare_urls = {
  "aplicacoes"     = "https://*.dominio.com.br"
  "cockpit"        = "https://cockpit.dominio.com.br"
  "painel_coolify" = "https://coolify.dominio.com.br"
  "realtime"       = "https://coolify-realtime.dominio.com.br"
}
```

---

## Estrutura do projeto

```
servidor-na-nuvem/
├── .gitignore                 # Ignora segredos (terraform.tfvars, *.tfstate, chaves)
├── create-server.sh           # Menu + perguntas + geração do tfvars + execução
└── terraform/
    ├── modules/
    │   ├── cloud-init/        # Módulo compartilhado de cloud-init
    │   │   ├── cloud-init.yaml.tftpl   # Template único usado por todas as clouds
    │   │   ├── main.tf                # Renderiza o template + outputs (rendered/base64)
    │   │   └── variables.tf           # ssh_public_key, os_user, cloud_name, cloudflared
    │   └── cloudflare-tunnel/ # Túnel Cloudflare + rotas + registros DNS
    │       ├── main.tf
    │       ├── variables.tf
    │       └── outputs.tf
    ├── aws/
    │   ├── main.tf            # Recursos (instância, key pair, security group, túnel)
    │   └── variables.tf       # Variáveis declaradas
    ├── gcp/
    │   ├── main.tf
    │   └── variables.tf
    ├── azure/
    │   ├── main.tf
    │   └── variables.tf
    ├── oci/
    │   ├── main.tf
    │   └── variables.tf
    └── proxmox/
        ├── main.tf
        └── variables.tf
```

---

## Configuração de disco e portas

Cada cloud (exceto Proxmox) pergunta o **tamanho do disco inicial** e quais **portas TCP** devem ser liberadas no firewall/security group. As respostas vão para o `terraform.tfvars` e podem ser ajustadas manualmente depois.

> **Usando Cloudflare Tunnel:** quando o cloudflared é habilitado, as perguntas de portas são **ignoradas** e o script grava `*_open_port_enable = false` com lista vazia. O servidor sobe **sem porta 22, 80, 443 ou qualquer outra porta aberta**; o acesso ao Cockpit e às aplicações acontece pelo túnel. Veja [Túnel Cloudflare (cloudflared)](#túnel-cloudflare-cloudflared).

### Tamanho do disco

| Cloud | Variável no `terraform.tfvars` | Padrão |
|-------|-------------------------------|--------|
| AWS | `aws_disk_size` | `50` (GB) |
| GCP | `gcp_disk_size` | `50` (GB) |
| Azure | `azure_disk_size` | `50` (GB) |
| OCI | `oci_disk_size` | `50` (GB) |

> No **Proxmox** o disco vem do template clonado e não é parametrizado.

### Portas abertas

No script, informe as portas **separadas por vírgula** (ex.: `22,80,443`); o script converte para a lista do Terraform (`[22, 80, 443]`).

| Cloud | Habilitar | Lista de portas | CIDR de origem | Padrão de portas |
|-------|-----------|-----------------|----------------|------------------|
| AWS | `aws_open_port_enable` | `aws_open_port_numbers` | `aws_open_port_cidr` | `[22, 80]` |
| GCP | `gcp_open_port_enable` | `gcp_open_port_numbers` | `gcp_open_port_cidr` | `[22, 80]` |
| Azure | `azure_open_port_enable` | `azure_open_port_numbers` | `azure_open_port_cidr` | `[22, 80]` |
| OCI | `oci_open_port_enable` | `oci_open_port_numbers` | `oci_open_port_cidr` | `[22]` |

- `*_open_port_enable = false` remove **todas** as regras de entrada (cuidado: pode bloquear o SSH).
- `*_open_port_cidr` restringe a origem (ex.: `203.0.113.10/32` para liberar só o seu IP). O padrão `0.0.0.0/0` libera para qualquer origem.
- No **Proxmox** o firewall é gerenciado no host, por isso não há variáveis de portas.

Exemplo de trecho do `terraform.tfvars` (AWS):

```hcl
aws_disk_size         = 50
aws_open_port_enable  = true
aws_open_port_numbers = [22, 80, 443]
aws_open_port_cidr    = "0.0.0.0/0"
```

---

## Túnel Cloudflare (cloudflared)

Opcional. Ao responder **`S`** para a pergunta *"Instalar o cloudflared e criar o túnel Cloudflare junto com o servidor"*, o script passa a perguntar os dados da Cloudflare e **deixa de perguntar as portas**: o servidor sobe com o cloudflared já instalado pelo cloud-init e **sem nenhuma porta aberta** (inclusive a 22). O acesso ao terminal é feito pelo **Cockpit** publicado no túnel.

O Terraform cria:

1. O **túnel** gerenciado remotamente na conta Cloudflare.
2. A **configuração de rotas** (ingress) do túnel.
3. Os **registros DNS** `CNAME` (proxied) para cada hostname.
4. O **token** do túnel, injetado no cloud-init para o conector subir junto com o servidor.

### Rotas criadas

Substitua `dominio.com.br` pelo domínio informado no questionário:

| Hostname | Serviço destino | Para que serve |
|----------|-----------------|----------------|
| `coolify.dominio.com.br` | `http://localhost:8000` | Painel do Coolify (rota padrão/catch-all) |
| `coolify-realtime.dominio.com.br` | `http://localhost:6001` | Notificações em tempo real (Pusher/WebSockets) |
| `cockpit.dominio.com.br` | `https://localhost:9090` | Cockpit: terminal sem a porta 22 e informações de hardware (TLS do origin não é validado) |
| `*.dominio.com.br` | `http://localhost:80` | Traefik: aplicações criadas no Coolify |

> As rotas pressupõem que o **Coolify/Traefik** já estejam instalados e ouvindo em `8000`, `6001` e `80`. O cloudflared apenas publica esses serviços; ele não instala o Coolify.
>
> A rota `*.dominio.com.br` é um `CNAME` wildcard na Cloudflare. Se a zona já tiver um registro `*` ou os hostnames acima, o `apply` falhará por conflito — ajuste/remova o registro existente antes.

### Pré-requisitos na Cloudflare

| Dado | Onde encontrar |
|------|----------------|
| **API Token** | Dashboard → My Profile → API Tokens → Create Token |
| **Account ID** | Dashboard → visão geral da conta (canto direito) ou URL `/accounts/<id>` |
| **Zone ID** | Dashboard → domínio → Overview (canto direito) |
| **Domínio base** | A zona já ativa na Cloudflare (ex.: `dominio.com.br`) |

Crie um token **com o mínimo de permissões**:

- **Account** → **Cloudflare Tunnel** → **Edit** (recurso: a conta usada)
- **Zone** → **DNS** → **Edit** (recurso: o domínio usado)

### Perguntas adicionais

Ao responder `S`:

```
? Instalar o cloudflared e criar o túnel Cloudflare junto com o servidor (S/n) [N]: S
? Cloudflare API Token:                         (digitado sem aparecer)
? Cloudflare Account ID:
? Cloudflare Zone ID:
? Domínio base gerenciado na Cloudflare (ex.: dominio.com.br): dominio.com.br
? Senha do usuário ubuntu para acesso ao Cockpit via túnel:  (digitado sem aparecer)
```

O script mostra as rotas que serão criadas e **não pergunta portas**. A senha do Cockpit é necessária para o login web; ela é gravada no `terraform.tfvars` (`user_password`) e configurada pelo cloud-init.

### Variáveis no `terraform.tfvars`

| Variável | Descrição |
|----------|-----------|
| `cloudflare_enable` | `true` instala o cloudflared e cria o túnel |
| `cloudflare_api_token` | API Token (sensível) |
| `cloudflare_account_id` | ID da conta Cloudflare |
| `cloudflare_zone_id` | ID da zona/domínio |
| `cloudflare_domain` | Domínio base (ex.: `dominio.com.br`) |
| `user_password` | Senha do usuário para login no Cockpit (sensível) |

Exemplo:

```hcl
cloudflare_enable     = true
cloudflare_api_token  = "seu-token-aqui"
cloudflare_account_id = "0123456789abcdef0123456789abcdef"
cloudflare_zone_id    = "fedcba9876543210fedcba9876543210"
cloudflare_domain     = "dominio.com.br"
user_password         = "senha-do-cockpit"
```

### Como a instalação acontece

1. O Terraform cria o túnel, a configuração e o DNS **antes** da VM (há dependência entre os módulos).
2. O cloud-init do servidor:
   - grava o token em `/etc/cloudflared/token` com permissão `0600`;
   - adiciona o repositório oficial da Cloudflare;
   - instala o pacote `cloudflared`;
   - executa `cloudflared service install` com o token, criando o serviço systemd;
   - remove o arquivo temporário do token;
   - reinicia a VM ao final (comportamento já existente do cloud-init).
3. Depois do boot, o conector aparece no dashboard da Cloudflare e as rotas ficam ativas.

No servidor, os comandos úteis são:

```bash
sudo systemctl status cloudflared
sudo journalctl -u cloudflared -f
```

### Se você NÃO quiser o túnel

Basta responder `N` (ou Enter). O comportamento continua **exatamente como antes**: o script pergunta as **portas a abrir** e o acesso é feito por SSH/IP público, sem criar nada na Cloudflare.

> **Atenção:** mudar `cloudflare_enable` para `false` e aplicar o Terraform **remove o túnel e os registros DNS** da Cloudflare. O servidor continua existindo, mas deixa de ser acessível pelas URLs do túnel.

---

## Segurança (o que NÃO vai para o GitHub)

O `.gitignore` já exclui do versionamento:

- `terraform.tfvars` e `*.tfvars` → credenciais
- `*.tfstate` e `*.tfstate.*` → estado pode conter dados sensíveis
- `.terraform/` → plugins e caches locais
- `*.pem`, `*.key`, `*.p12` → chaves privadas
- `*-private-key.json` e `*credentials*.json` → arquivos de credenciais

**Nunca** force (`git add -f`) o `terraform.tfvars` no repositório.

Com o **Cloudflare Tunnel**, o `terraform.tfstate` também guarda o token do túnel (gerado pelo Terraform) e o `terraform.tfvars` guarda a API Token. Por isso os dois arquivos continuam ignorados e o token do túnel é marcado como `sensitive` no Terraform.

---

## Pré-requisitos por cloud

### 1. AWS

| Dado | Onde encontrar |
|------|----------------|
| Access Key ID | IAM → Users → seu usuário → Security credentials → Create access key |
| Secret Access Key | Mesmo local (só aparece na criação da chave) |
| Região | Ex.: `us-east-1`, `sa-east-1` |

A conta precisa de permissão para criar EC2, KeyPair e Security Group.

### 2. GCP

| Dado | Onde encontrar |
|------|----------------|
| Project ID | Console → seletor de projeto |
| Arquivo de credenciais | IAM & Admin → Service Accounts → criar chave JSON |

Habilite a **Compute Engine API** no projeto.

### 3. Azure

| Dado | Onde encontrar |
|------|----------------|
| Subscription ID | Portal → Subscriptions |
| Tenant ID | Azure Active Directory → Properties |
| Client ID e Secret | App registrations → seu app → Certificates & secrets |

Crie um **Service Principal** com `az ad sp create-for-rbac`.

### 4. OCI (Oracle)

| Dado | Onde encontrar |
|------|----------------|
| Tenancy OCID | Profile → Tenancy |
| User OCID | Profile → User |
| Fingerprint | Após subir a chave pública de API |
| Chave privada PEM | Gerada com `openssl` e registrada no console |

### 5. Proxmox VE

| Dado | Onde encontrar |
|------|----------------|
| URL da API | `https://seu-pve:8006/api2/json` |
| Token ID | Datacenter → Permissions → API Tokens |
| Token Secret | Gerado junto com o token |
| Node | Ex.: `pve` |
| Template ID | ID do template com **cloud-init** (ex.: 9000) |

> É necessário ter um template de VM com cloud-init preparado no Proxmox. O script clona esse template.

---

## Comandos úteis

| Ação | Comando |
|------|---------|
| Re-executar o menu | `./create-server.sh` |
| Ver o que será criado | `cd terraform/<cloud> && terraform plan` |
| Destruir o servidor | `cd terraform/<cloud> && terraform destroy` |
| Validar sintaxe | `cd terraform/<cloud> && terraform validate` |
| Formatar arquivos | `terraform fmt -recursive terraform/` |
| Validar o script shell | `shellcheck create-server.sh` |
| Ver URLs do túnel | `cd terraform/<cloud> && terraform output cloudflare_urls` |
| Ver status do cloudflared (no servidor) | `sudo systemctl status cloudflared` |
| Acompanhar logs do cloudflared (no servidor) | `sudo journalctl -u cloudflared -f` |

---

## Exemplo completo (AWS)

```bash
$ ./create-server.sh

  1) AWS (Amazon Web Services)
  2) GCP (Google Cloud Platform)
  3) Azure (Microsoft)
  4) OCI (Oracle Cloud Infrastructure)
  5) Proxmox VE (on-premise)
  0) Sair

? Selecione a cloud desejada: 1

=== AWS ===
? AWS Access Key ID: AKIA...                (oculto)
? AWS Secret Access Key: ********           (oculto)
? Região [us-east-1]: sa-east-1
? Tipo de instância [t3.micro]:
? Tamanho do disco inicial em GB [50]: 100
? Nome do servidor [servidor-basico]: meu-servidor
? Instalar o cloudflared e criar o túnel Cloudflare junto com o servidor (S/n) [N]:
? Habilitar abertura de portas customizadas no Security Group (S/n) [S]:
? Portas a abrir (separadas por vírgula) [22,80]: 22,80,443
? CIDR de origem permitido para as portas [0.0.0.0/0]:
? ID da AMI (vazio = Ubuntu 22.04 LTS) []:
? Caminho da chave pública SSH [/home/usuario/.ssh/id_rsa.pub]:

terraform.tfvars gerado em /home/usuario/servidor-na-nuvem/terraform/aws
Executando Terraform em /home/usuario/servidor-na-nuvem/terraform/aws
...
? Aplicar as mudanças agora (S/n): S

Apply complete!

public_ip = "18.230.100.42"
ssh_command = "ssh -i ~/.ssh/id_rsa ubuntu@18.230.100.42"
cloud_init_log_command = "sudo tail -f /var/log/cloud-init-output.log"
cloudflare_urls = {}
```

### Exemplo com Cloudflare Tunnel (AWS)

```bash
? Nome do servidor [servidor-basico]: meu-servidor
? Instalar o cloudflared e criar o túnel Cloudflare junto com o servidor (S/n) [N]: S
Com o cloudflared habilitado, NÃO é necessário abrir portas no servidor (ex.: 22).
O acesso será feito pelo túnel Cloudflare, inclusive ao Cockpit.
? Cloudflare API Token:                         (oculto)
? Cloudflare Account ID: 0123456789abcdef0123456789abcdef
? Cloudflare Zone ID: fedcba9876543210fedcba9876543210
? Domínio base gerenciado na Cloudflare (ex.: dominio.com.br): dominio.com.br
? Senha do usuário ubuntu para acesso ao Cockpit via túnel:  (oculto)

Rotas que serão criadas no túnel:
  https://coolify.dominio.com.br          -> http://localhost:8000 (painel do Coolify)
  https://coolify-realtime.dominio.com.br -> http://localhost:6001 (notificações em tempo real)
  https://cockpit.dominio.com.br          -> https://localhost:9090 (terminal/Cockpit, sem porta 22)
  https://*.dominio.com.br                -> http://localhost:80   (aplicações via Traefik)

? Caminho da chave pública SSH [/home/usuario/.ssh/id_rsa.pub]:
...
Apply complete!

cloudflare_urls = {
  "aplicacoes"     = "https://*.dominio.com.br"
  "cockpit"        = "https://cockpit.dominio.com.br"
  "painel_coolify" = "https://coolify.dominio.com.br"
  "realtime"       = "https://coolify-realtime.dominio.com.br"
}
```

---

## Solução de problemas

| Problema | Causa provável | Solução |
|----------|----------------|---------|
| `terraform não encontrado no PATH` | Terraform não instalado | Instale o Terraform |
| `Chave pública não encontrada` | Caminho do SSH errado | Gere com `ssh-keygen` e informe o caminho correto |
| `Access Denied` na cloud | Permissões insuficientes | Verifique as permissões da conta/role |
| Erro de autenticação | Credencial copiada errada | Re-execute o script e confira os valores |
| Template não encontrado (Proxmox) | Template sem cloud-init | Prepare o template com cloud-init |
| `cloudflare_urls = {}` | `cloudflare_enable = false` | Regenere o `terraform.tfvars` respondendo `S` ao cloudflared |
| Erro 403/autenticação na Cloudflare | API Token sem permissões | Inclua `Account > Cloudflare Tunnel > Edit` e `Zone > DNS > Edit` |
| Registro DNS já existe | Já há `coolify`, `cockpit`, `*` etc. na zona | Remova/ajuste o registro antigo e rode o `apply` novamente |
| `cockpit.dominio.com.br` retorna 502 | Cockpit parado ou ainda iniciando | `sudo systemctl status cockpit.socket`; aguarde o cloud-init/reboot |
| cloudflared não conecta | Token inválido ou saída bloqueada | `sudo journalctl -u cloudflared -f` e confira `cloudflare_enable`/token |
| Não consigo SSH com o túnel ativo | Comportamento esperado | Use `https://cockpit.dominio.com.br` (porta 22 fechada) |
