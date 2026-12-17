variable "github-apply-application-display-name" {
  default = "github-automation"
}

variable "github-plan-application-display-name" {
  default = "github-pull-request"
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

variable "voice_ai_openai_api_key" {
  description = "OpenAI API key used by the Realtime media bridge."
  type        = string
  sensitive   = true
  default     = null
}

variable "voice_ai_twilio_auth_token" {
  description = "Twilio auth token used to validate incoming call webhooks."
  type        = string
  sensitive   = true
  default     = null
}
