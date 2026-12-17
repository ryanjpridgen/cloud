resource "azuread_group" "key-creator" {
  display_name     = "Key Creator"
  security_enabled = true
}

data "azuread_application" "github-apply" {
  display_name = var.github-apply-application-display-name
}

data "azuread_application" "github-plan" {
  display_name = var.github-plan-application-display-name
}
