variable "github-apply-application-display-name" {
  default = "github-automation"
}

variable "github-plan-application-display-name" {
  default = "github-pull-request"
}

variable "mca_billing_account_name" {
  type = string
}

variable "mca_billing_profile_name" {
  type = string
}

variable "mca_invoice_section_name" {
  type = string
}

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
