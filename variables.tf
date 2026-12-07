variable "github_oauth_client_id" {
  type = string
  description = "The client ID of the github oauth app for zero trust identity."
}

variable "github_oauth_secret" {
  type = string
  sensitive = true
  description = "The client secret of the github oauth app."
}