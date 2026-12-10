terraform {
  backend "azurerm" {
    use_oidc         = true
    use_azuread_auth = true
  }

  required_providers {
    # cloudflare = {
    #   source  = "cloudflare/cloudflare"
    #   version = "~> 5"
    # }
    azuread = {
      source  = "hashicorp/azuread"
      version = "~> 3"
    }
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 5"
    }
  }
}

# provider "cloudflare" {}

provider "azuread" {}

provider "azurerm" {
  features {}
}

# data "cloudflare_account" "primary" {
#   filter = {
#     name = "ryanjpridgen"
#   }
# }

# data "cloudflare_zone" "zaridias" {
#   filter = {
#     name = "zaridias.com"
#     account = {
#       id = data.cloudflare_account.primary.account_id
#     }
#   }
# }

data "azuread_client_config" "current" {}

resource "azuread_application" "test" {
  display_name = "test"
  owners       = [data.azuread_client_config.current.object_id]
}

resource "azuread_service_principal" "test" {
  client_id                    = azuread_application.test.client_id
  app_role_assignment_required = false
  owners                       = [data.azuread_client_config.current.object_id]
}

resource "azurerm_resource_group" "test" {
  name     = "zaridias-rg-test"
  location = "East US 2"
}

resource "azurerm_role_assignment" "test" {
  scope                = azurerm_resource_group.test.id
  role_definition_name = "Contributor"
  principal_id         = azuread_service_principal.test.object_id
  principal_type       = "ServicePrincipal"
}

# resource "cloudflare_zone_setting" "ssl" {
#   zone_id    = data.cloudflare_zone.zaridias.zone_id
#   setting_id = "ssl"
#   value      = "strict"
# }

# resource "cloudflare_zone_setting" "always_use_https" {
#   zone_id    = data.cloudflare_zone.zaridias.zone_id
#   setting_id = "always_use_https"
#   value      = "on"
# }

# resource "cloudflare_zone_setting" "tls_1_3" {
#   zone_id    = data.cloudflare_zone.zaridias.zone_id
#   setting_id = "tls_1_3"
#   value      = "zrt"
# }

# resource "cloudflare_zone_dnssec" "zaridias" {
#   zone_id             = data.cloudflare_zone.zaridias.zone_id
#   dnssec_multi_signer = false
#   dnssec_use_nsec3    = false
#   dnssec_presigned    = false
# }

# resource "cloudflare_zero_trust_organization" "zaridias" {
#   account_id                = data.cloudflare_account.primary.account_id
#   auth_domain               = "zaridias.cloudflareaccess.com"
#   name                      = "Zaridias"
#   auto_redirect_to_identity = true
#   is_ui_read_only           = true
# }

# resource "cloudflare_zero_trust_access_identity_provider" "github" {
#   name    = "Github"
#   zone_id = data.cloudflare_zone.zaridias.zone_id
#   type    = "github"
#   config = {
#     client_id     = var.github_oauth_client_id
#     client_secret = var.github_oauth_secret
#   }
# }

# resource "cloudflare_zero_trust_access_policy" "warp_allow" {
#   name       = "Warp Allow"
#   decision   = "allow"
#   account_id = data.cloudflare_account.primary.account_id

#   include = [{
#     login_method = {
#       id = cloudflare_zero_trust_access_identity_provider.github.id
#     }
#   }]
# }

# resource "cloudflare_zero_trust_access_application" "warp" {
#   name                      = "WARP Enrollment"
#   type                      = "warp"
#   account_id                = data.cloudflare_account.primary.account_id
#   auto_redirect_to_identity = true
#   allowed_idps = [
#     cloudflare_zero_trust_access_identity_provider.github.id
#   ]
#   policies = [{
#     id         = cloudflare_zero_trust_access_policy.warp_allow.id
#     precedence = 1
#   }]
# }

# resource "cloudflare_zero_trust_device_default_profile" "zaridias" {
#   account_id           = data.cloudflare_account.primary.account_id
#   tunnel_protocol      = "masque"
#   allowed_to_leave     = false
#   switch_locked        = true
#   uninstall_protection = true
#   enable_netbt         = false
# }

# resource "cloudflare_zero_trust_device_subnet" "default" {
#   account_id         = data.cloudflare_account.primary.account_id
#   name               = "Azure"
#   network            = "172.16.0.0/16"
#   is_default_network = true
# }

# resource "cloudflare_zero_trust_device_settings" "default" {
#   account_id                            = data.cloudflare_account.primary.account_id
#   disable_for_time                      = 0
#   gateway_proxy_enabled                 = true
#   gateway_udp_proxy_enabled             = true
#   root_certificate_installation_enabled = true
#   use_zt_virtual_ip                     = true
# }

# resource "cloudflare_zero_trust_gateway_certificate" "default" {
#   account_id = data.cloudflare_account.primary.account_id
#   activate   = true
# }

# resource "cloudflare_zero_trust_gateway_settings" "default" {
#   account_id = data.cloudflare_account.primary.account_id
#   settings = {
#     activity_log = {
#       enabled = true
#     }
#     tls_decrypt = {
#       enabled = false
#     }
#     certificate = {
#       id = cloudflare_zero_trust_gateway_certificate.default.id
#     }
#   }
# }

# resource "cloudflare_zero_trust_device_default_profile_certificates" "default" {
#   zone_id = data.cloudflare_zone.zaridias.zone_id
#   enabled = true
# }
