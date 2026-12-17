data "azurerm_billing_mca_account_scope" "this" {
  billing_account_name = var.mca_billing_account_name
  billing_profile_name = var.mca_billing_profile_name
  invoice_section_name = var.mca_invoice_section_name
}

resource "azurerm_subscription" "plataforma" {
  subscription_name = "Plataforma"
  billing_scope_id = data.azurerm_billing_mca_account_scope.this.id
  workload = "Production"
}

module "production-key-vault" {
  source = "./modules/azure-key-vault"

  depends_on = [ azurerm_subscription.plataforma ]
  
  resource-prefix = "prod"
  subscription-id = azurerm_subscription.plataforma.subscription_id
  principle-id-contributor = data.azuread_application.github-apply.client_id
  principle-id-lector = data.azuread_application.github-plan.client_id
  principal-id-user-group = azuread_group.key-creator.object_id
}

resource "azurerm_subscription" "plataforma-desarollo" {
  subscription_name = azurerm_subscription.plataforma.subscription_name
  subscription_id = azurerm_subscription.plataforma.id
  workload = "DevTest"
  alias = "desarollo"
}

module "desarollo-key-vault" {
  source = "./modules/azure-key-vault"

  depends_on = [ azurerm_subscription.plataforma-desarollo ]
  
  resource-prefix = "dev"
  subscription-id = azurerm_subscription.plataforma-desarollo.subscription_id
  principle-id-contributor = data.azuread_application.github-apply.client_id
  principle-id-lector = data.azuread_application.github-plan.client_id
  principal-id-user-group = azuread_group.key-creator.object_id
}
