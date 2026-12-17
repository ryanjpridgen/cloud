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

resource "azurerm_subscription" "plataforma-desarollo" {
  subscription_name = azurerm_subscription.plataforma.subscription_name
  subscription_id = azurerm_subscription.plataforma.id
  workload = "DevTest"
  alias = "desarollo"
}