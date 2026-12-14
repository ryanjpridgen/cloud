locals {
  voice_ai_storage_services          = toset(["blob", "queue", "table"])
  voice_ai_deployment_container_name = "function-deployments"
}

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

  https_traffic_only_enabled      = true
  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = false
  public_network_access           = "Disabled"
  shared_access_key_enabled       = false
  default_to_oauth_authentication = true
}

data "azapi_resource" "voice_ai_blob_service" {
  type      = "Microsoft.Storage/storageAccounts/blobServices@2023-05-01"
  parent_id = azurerm_storage_account.voice_ai.id
  name      = "default"
}

resource "azapi_resource" "voice_ai_deployment_container" {
  type      = "Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01"
  parent_id = data.azapi_resource.voice_ai_blob_service.id
  name      = local.voice_ai_deployment_container_name
  body = {
    properties = {
      publicAccess = "None"
    }
  }
}

# Keep the existing deployment container and its blobs if state still tracks the old AzureRM resource.
removed {
  from = azurerm_storage_container.voice_ai

  lifecycle {
    destroy = false
  }
}

resource "azurerm_private_dns_zone" "voice_ai_storage" {
  for_each = local.voice_ai_storage_services

  name                = "privatelink.${each.key}.core.windows.net"
  resource_group_name = azurerm_resource_group.network.name
}

resource "azurerm_private_dns_zone_virtual_network_link" "voice_ai_storage" {
  for_each = local.voice_ai_storage_services

  name                 = "voice-ai-storage-${each.key}-link"
  private_dns_zone_id  = azurerm_private_dns_zone.voice_ai_storage[each.key].id
  virtual_network_id   = module.avm-res-network-virtualnetwork.resource_id
  registration_enabled = false
}

resource "azurerm_private_endpoint" "voice_ai_storage" {
  for_each = local.voice_ai_storage_services

  name                = "voice-ai-storage-${each.key}"
  location            = azurerm_resource_group.network.location
  resource_group_name = azurerm_resource_group.network.name
  subnet_id           = module.avm-res-network-virtualnetwork.subnets["voice_ai_private_endpoints"].resource_id

  private_service_connection {
    name                           = "voice-ai-storage-${each.key}-connection"
    private_connection_resource_id = azurerm_storage_account.voice_ai.id
    subresource_names              = [each.key]
    is_manual_connection           = false
  }

  private_dns_zone_group {
    name                 = "storage-dns-zone-group"
    private_dns_zone_ids = [azurerm_private_dns_zone.voice_ai_storage[each.key].id]
  }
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
  storage_container_endpoint  = "${azurerm_storage_account.voice_ai.primary_blob_endpoint}${local.voice_ai_deployment_container_name}"
  storage_authentication_type = "SystemAssignedIdentity"

  runtime_name    = "python"
  runtime_version = "3.12"

  https_only                    = true
  public_network_access_enabled = true

  site_config {
    websockets_enabled = true
  }

  identity {
    type = "SystemAssigned"
  }

  depends_on = [
    azapi_resource.voice_ai_deployment_container,
    azurerm_private_endpoint.voice_ai_storage,
    azurerm_private_dns_zone_virtual_network_link.voice_ai_storage,
  ]

  # No always_ready instances are configured, so the app scales to zero and
  # uses on-demand Flex Consumption billing without an idle compute baseline.
}

resource "azurerm_role_assignment" "voice_ai_storage_blob_data_owner" {
  scope                = azurerm_storage_account.voice_ai.id
  role_definition_name = "Storage Blob Data Owner"
  principal_id         = azurerm_function_app_flex_consumption.voice_ai.identity[0].principal_id
  principal_type       = "ServicePrincipal"

  # The Function App's system-assigned principal can take time to appear in Entra ID.
  skip_service_principal_aad_check = true
}

resource "azurerm_role_assignment" "voice_ai_storage_table_data_contributor" {
  scope                = azurerm_storage_account.voice_ai.id
  role_definition_name = "Storage Table Data Contributor"
  principal_id         = azurerm_function_app_flex_consumption.voice_ai.identity[0].principal_id
  principal_type       = "ServicePrincipal"

  # Functions can write host diagnostics to Table Storage.
  skip_service_principal_aad_check = true
}

output "voice_ai_function_app_url" {
  description = "HTTPS endpoint for the VoiceGateway Function App."
  value       = "https://${azurerm_function_app_flex_consumption.voice_ai.default_hostname}"
}
