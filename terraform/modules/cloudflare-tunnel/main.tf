terraform {
  required_version = ">= 1.3"

  required_providers {
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 5.29"
    }

    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
}

resource "random_bytes" "tunnel_secret" {
  length = 32
}

# Túnel gerenciado remotamente: a configuração de rotas fica na Cloudflare
# (recurso abaixo), e o servidor só recebe o token para conectar o conector.
resource "cloudflare_zero_trust_tunnel_cloudflared" "tunnel" {
  account_id    = var.account_id
  name          = var.tunnel_name
  tunnel_secret = random_bytes.tunnel_secret.base64
  config_src    = "cloudflare"
}

data "cloudflare_zero_trust_tunnel_cloudflared_token" "token" {
  account_id = var.account_id
  tunnel_id  = cloudflare_zero_trust_tunnel_cloudflared.tunnel.id
}

locals {
  domain = trimsuffix(var.domain, ".")
  routes = {
    coolify = {
      hostname      = "coolify.${local.domain}"
      service       = "http://localhost:8000"
      no_tls_verify = false
    }
    coolify_realtime = {
      hostname      = "coolify-realtime.${local.domain}"
      service       = "http://localhost:6001"
      no_tls_verify = false
    }
    cockpit = {
      hostname      = "cockpit.${local.domain}"
      service       = "https://localhost:9090"
      no_tls_verify = true
    }
    wildcard = {
      hostname      = "*.${local.domain}"
      service       = "http://localhost:80"
      no_tls_verify = false
    }
  }
}

resource "cloudflare_zero_trust_tunnel_cloudflared_config" "config" {
  account_id = var.account_id
  tunnel_id  = cloudflare_zero_trust_tunnel_cloudflared.tunnel.id

  config = {
    ingress = [
      {
        hostname = local.routes.coolify.hostname
        service  = local.routes.coolify.service
      },
      {
        hostname = local.routes.coolify_realtime.hostname
        service  = local.routes.coolify_realtime.service
      },
      {
        hostname = local.routes.cockpit.hostname
        service  = local.routes.cockpit.service
        origin_request = {
          no_tls_verify = local.routes.cockpit.no_tls_verify
        }
      },
      {
        hostname = local.routes.wildcard.hostname
        service  = local.routes.wildcard.service
      },
      # Rota padrão (catch-all) exigida pelo cloudflared.
      {
        service = local.routes.coolify.service
      },
    ]
  }
}

resource "cloudflare_dns_record" "routes" {
  for_each = local.routes

  zone_id = var.zone_id
  name    = each.value.hostname
  type    = "CNAME"
  content = "${cloudflare_zero_trust_tunnel_cloudflared.tunnel.id}.cfargotunnel.com"
  proxied = true
  ttl     = 1
}
