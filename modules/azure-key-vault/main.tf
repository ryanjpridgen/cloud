terraform {
  required_providers {
    azurerm = {
      source = "hashicorp/azurerm"
    }
  }
}

provider "azurerm" {
  subscription_id = var.subscription-id

  features {}
}

data "azurerm_subscription" "this" {}

resource "azurerm_resource_provider_registration" "key-vault" {
  name = "Microsoft.KeyVault"
}

resource "azurerm_role_definition" "key-creator" {
  name              = "Key Vault Key Creator"
  description       = "Can only create or update secrets in key vaults."
  scope             = data.azurerm_subscription.this.subscription_id
  assignable_scopes = [data.azurerm_subscription.this.subscription_id]

  permissions {
    data_actions = [
      "Microsoft.KeyVault/vaults/secrets/setSecret/action"
    ]
  }

  depends_on = [azurerm_resource_provider_registration.key-vault]
}

resource "azurerm_resource_group" "kv" {
  name     = "${var.resource-prefix}-kv"
  location = "East US"
}

data "azuread_service_principal" "github-apply" {
  client_id = var.principle-id-contributor
}

data "azuread_service_principal" "github-plan" {
  client_id = var.principle-id-lector
}

resource "azurerm_role_assignment" "github-apply-kv-contributor" {
  scope                = azurerm_key_vault.api-providers.id
  role_definition_name = "Key Vault Contributor"
  principal_id         = data.azuread_service_principal.github-apply.object_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_role_assignment" "github-plan-kv-read" {
  scope                = azurerm_key_vault.api-providers.id
  role_definition_name = "Key Vault Reader"
  principal_id         = data.azuread_service_principal.github-plan.object_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_role_assignment" "key-creator" {
  scope              = azurerm_resource_group.kv.id
  role_definition_id = azurerm_role_definition.key-creator.role_definition_resource_id
  principal_id       = var.principal-id-user-group
  principal_type     = "Group"
}

resource "azurerm_key_vault" "api-providers" {
  name                       = "${var.resource-prefix}-api-provider-kv"
  resource_group_name        = azurerm_resource_group.kv.name
  location                   = azurerm_resource_group.kv.location
  tenant_id                  = data.azurerm_subscription.this.tenant_id
  rbac_authorization_enabled = true
  sku_name                   = "standard"

  depends_on = [azurerm_resource_provider_registration.key-vault]
}
