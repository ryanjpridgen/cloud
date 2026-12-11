variable "ssh_public_key" {
  type = string
}

variable "cloudflared_tunnel_token_azure" {
  type      = string
  sensitive = true
  default   = "."
}

variable "cloudflared_release" {
  type    = string
  default = "https://github.com/cloudflare/cloudflared/releases/download/2026.12.0/cloudflared-linux-amd64.deb"
}
