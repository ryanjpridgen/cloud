resource "azurerm_resource_provider_registration" "key-vault" {
  name = "Microsoft.KeyVault"
}

resource "azuread_group" "key-creator" {
  display_name     = "Key Creator"
  security_enabled = true
}

resource "azurerm_role_definition" "key-creator" {
  name              = "Key Vault Key Creator"
  description       = "Can only create or update secrets in key vaults."
  scope             = data.azurerm_subscription.this.id
  assignable_scopes = [data.azurerm_subscription.this.id]

  permissions {
    data_actions = [
      "Microsoft.KeyVault/vaults/secrets/setSecret/action"
    ]
  }

  depends_on = [azurerm_resource_provider_registration.key-vault]
}

resource "azurerm_resource_group" "kv" {
  name     = "zaridias-kv"
  location = "East US"
}

data "azuread_application" "github-apply" {
  display_name = var.github-apply-application-display-name
}

data "azuread_application" "github-plan" {
  display_name = var.github-plan-application-display-name
}

data "azuread_service_principal" "github-apply" {
  client_id = data.azuread_application.github-apply.client_id
}

data "azuread_service_principal" "github-plan" {
  client_id = data.azuread_application.github-plan.client_id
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
  principal_id       = azuread_group.key-creator.object_id
  principal_type     = "Group"
}

resource "azurerm_key_vault" "api-providers" {
  name                       = "zaridias-api-provider-kv"
  resource_group_name        = azurerm_resource_group.kv.name
  location                   = azurerm_resource_group.kv.location
  tenant_id                  = data.azurerm_subscription.this.tenant_id
  rbac_authorization_enabled = true
  sku_name                   = "standard"

  depends_on = [azurerm_resource_provider_registration.key-vault]
}
