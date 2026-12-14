resource "random_string" "voice_ai_suffix" {
  length  = 8
  lower   = true
  numeric = true
  special = false
  upper   = false
}

resource "azurerm_storage_account" "voice_ai" {
  name                     = "voiceai${random_string.voice_ai_suffix.result}"
  resource_group_name      = azurerm_resource_group.network.name
  location                 = azurerm_resource_group.network.location
  account_tier             = "Standard"
  account_replication_type = "LRS"

  https_traffic_only_enabled = true
  min_tls_version            = "TLS1_2"
}

resource "azurerm_storage_container" "voice_ai" {
  name                  = "function-deployments"
  storage_account_id    = azurerm_storage_account.voice_ai.id
  container_access_type = "private"
}

resource "azurerm_service_plan" "voice_ai" {
  name                = "voice-ai-flex-consumption"
  resource_group_name = azurerm_resource_group.network.name
  location            = azurerm_resource_group.network.location
  os_type             = "Linux"
  sku_name            = "FC1"
}

resource "azurerm_function_app_flex_consumption" "voice_ai" {
  name                      = "voice-ai-${random_string.voice_ai_suffix.result}"
  resource_group_name       = azurerm_resource_group.network.name
  location                  = azurerm_resource_group.network.location
  service_plan_id           = azurerm_service_plan.voice_ai.id
  virtual_network_subnet_id = module.avm-res-network-virtualnetwork.subnets["voice_ai"].resource_id

  storage_container_type      = "blobContainer"
  storage_container_endpoint  = azurerm_storage_container.voice_ai.url
  storage_authentication_type = "StorageAccountConnectionString"
  storage_access_key          = azurerm_storage_account.voice_ai.primary_access_key

  runtime_name    = "python"
  runtime_version = "3.12"

  https_only                    = true
  public_network_access_enabled = true

  site_config {
    websockets_enabled = true
  }

  # No always_ready instances are configured, so the app scales to zero and
  # uses on-demand Flex Consumption billing without an idle compute baseline.
}

output "voice_ai_function_app_url" {
  description = "HTTPS endpoint for the VoiceGateway Function App."
  value       = "https://${azurerm_function_app_flex_consumption.voice_ai.default_hostname}"
}
