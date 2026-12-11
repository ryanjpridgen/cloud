variable "ssh_public_key" {
  type = string
}

variable "cloudflared_tunnel_token_azure" {
  type      = string
  sensitive = true
  default   = "."
}
