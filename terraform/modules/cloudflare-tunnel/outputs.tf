output "tunnel_id" {
  description = "ID do túnel Cloudflare"
  value       = cloudflare_zero_trust_tunnel_cloudflared.tunnel.id
}

output "tunnel_token" {
  description = "Token usado pelo cloudflared para conectar o túnel"
  value       = data.cloudflare_zero_trust_tunnel_cloudflared_token.token.token
  sensitive   = true
}

output "urls" {
  description = "URLs publicadas pelo túnel"
  value = {
    painel_coolify = "https://${local.routes.coolify.hostname}"
    realtime       = "https://${local.routes.coolify_realtime.hostname}"
    cockpit        = "https://${local.routes.cockpit.hostname}"
    aplicacoes     = "https://${local.routes.wildcard.hostname}"
  }
}
