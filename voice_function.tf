locals {
  voice_ai_storage_services          = toset(["blob", "queue", "table"])
  voice_ai_deployment_container_name = "function-deployments"
  voice_ai_function_app_name         = "voice-ai-${random_string.voice_ai_suffix.result}"
  voice_ai_media_app_name            = "voice-ai-media-${random_string.voice_ai_suffix.result}"
  voice_ai_function_hostname         = "${local.voice_ai_function_app_name}.azurewebsites.net"
  voice_ai_media_placeholder_image   = "mcr.microsoft.com/azuredocs/containerapps-helloworld:latest"

  voice_ai_function_app_settings = merge(
    {
      FUNCTIONS_WORKER_RUNTIME  = "python"
      AzureWebJobsFeatureFlags  = "EnableWorkerIndexing"
      VOICE_MEDIA_STREAM_URL    = "wss://${azurerm_container_app.voice_ai.ingress[0].fqdn}/media-stream"
      VOICE_SESSION_SIGNING_KEY = random_password.voice_ai_session_signing.result
    },
    var.voice_ai_twilio_auth_token == null ? {} : { TWILIO_AUTH_TOKEN = var.voice_ai_twilio_auth_token },
  )
}

resource "random_string" "voice_ai_suffix" {
  length  = 8
  lower   = true
  numeric = true
  special = false
  upper   = false
}

resource "random_password" "voice_ai_session_signing" {
  length  = 64
  special = false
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

resource "azurerm_container_registry" "voice_ai" {
  name                = "voiceai${random_string.voice_ai_suffix.result}"
  resource_group_name = azurerm_resource_group.network.name
  location            = azurerm_resource_group.network.location
  sku                 = "Basic"
  admin_enabled       = false
}

resource "azurerm_user_assigned_identity" "voice_ai_acr_pull" {
  name                = "voice-ai-acr-pull-${random_string.voice_ai_suffix.result}"
  resource_group_name = azurerm_resource_group.network.name
  location            = azurerm_resource_group.network.location
}

resource "azurerm_role_assignment" "voice_ai_acr_pull" {
  scope                = azurerm_container_registry.voice_ai.id
  role_definition_name = "AcrPull"
  principal_id         = azurerm_user_assigned_identity.voice_ai_acr_pull.principal_id
  principal_type       = "ServicePrincipal"

  skip_service_principal_aad_check = true
}

resource "azurerm_container_app_environment" "voice_ai" {
  name                = "voice-ai-${random_string.voice_ai_suffix.result}"
  resource_group_name = azurerm_resource_group.network.name
  location            = azurerm_resource_group.network.location

  # Omit a Log Analytics workspace to avoid a fixed workspace charge. The platform streams logs.
  workload_profile {
    name                  = "Consumption"
    workload_profile_type = "Consumption"
  }
}

resource "azurerm_container_app" "voice_ai" {
  name                         = local.voice_ai_media_app_name
  resource_group_name          = azurerm_resource_group.network.name
  container_app_environment_id = azurerm_container_app_environment.voice_ai.id
  revision_mode                = "Single"
  workload_profile_name        = "Consumption"

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.voice_ai_acr_pull.id]
  }

  registry {
    server   = azurerm_container_registry.voice_ai.login_server
    identity = azurerm_user_assigned_identity.voice_ai_acr_pull.id
  }

  template {
    min_replicas = 0
    max_replicas = 20

    http_scale_rule {
      name                = "active-voice-connections"
      concurrent_requests = "10"
    }

    container {
      name   = "voice-media-bridge"
      image  = local.voice_ai_media_placeholder_image
      cpu    = 0.5
      memory = "1Gi"

      env {
        name        = "VOICE_SESSION_SIGNING_KEY"
        secret_name = "voice-session-signing-key"
      }

      env {
        name  = "OPENAI_REALTIME_MODEL"
        value = "gpt-realtime"
      }

      env {
        name  = "OPENAI_REALTIME_VOICE"
        value = "marin"
      }

      dynamic "env" {
        for_each = var.voice_ai_openai_api_key == null ? [] : [var.voice_ai_openai_api_key]
        content {
          name        = "OPENAI_API_KEY"
          secret_name = "openai-api-key"
        }
      }
    }
  }

  ingress {
    external_enabled           = true
    target_port                = 8080
    transport                  = "http"
    allow_insecure_connections = false

    traffic_weight {
      latest_revision = true
      percentage      = 100
    }
  }

  secret {
    name  = "voice-session-signing-key"
    value = random_password.voice_ai_session_signing.result
  }

  dynamic "secret" {
    for_each = var.voice_ai_openai_api_key == null ? [] : [var.voice_ai_openai_api_key]
    content {
      name  = "openai-api-key"
      value = secret.value
    }
  }

  lifecycle {
    # The main workflow builds and deploys the image after Terraform creates the registry.
    ignore_changes = [template[0].container[0].image]
  }

  depends_on = [
    azurerm_role_assignment.voice_ai_acr_pull,
  ]
}

resource "azurerm_function_app_flex_consumption" "voice_ai" {
  name                      = local.voice_ai_function_app_name
  resource_group_name       = azurerm_resource_group.network.name
  location                  = azurerm_resource_group.network.location
  service_plan_id           = azurerm_service_plan.voice_ai.id
  virtual_network_subnet_id = module.avm-res-network-virtualnetwork.subnets["voice_ai"].resource_id

  storage_container_type      = "blobContainer"
  storage_container_endpoint  = "${azurerm_storage_account.voice_ai.primary_blob_endpoint}${local.voice_ai_deployment_container_name}"
  storage_authentication_type = "SystemAssignedIdentity"
  app_settings                = local.voice_ai_function_app_settings

  runtime_name    = "python"
  runtime_version = "3.12"

  https_only                    = true
  public_network_access_enabled = true

  # Flex Consumption uses blob package deployment and doesn't use Azure Files content shares.
  site_config {}

  identity {
    type = "SystemAssigned"
  }

  depends_on = [
    azapi_resource.voice_ai_deployment_container,
    azurerm_private_endpoint.voice_ai_storage,
    azurerm_private_dns_zone_virtual_network_link.voice_ai_storage,
    azurerm_container_app.voice_ai,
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

  # Preserve the Function App's managed-identity access to the secured storage account.
  skip_service_principal_aad_check = true
}

output "voice_ai_function_app_name" {
  description = "Name of the Python Flex Consumption Function App."
  value       = azurerm_function_app_flex_consumption.voice_ai.name
}

output "voice_ai_function_app_url" {
  description = "HTTPS endpoint for the VoiceGateway Function App."
  value       = "https://${azurerm_function_app_flex_consumption.voice_ai.default_hostname}"
}

output "voice_ai_incoming_call_webhook" {
  description = "Twilio Voice webhook URL for incoming calls."
  value       = "https://${azurerm_function_app_flex_consumption.voice_ai.default_hostname}/api/voice/incoming"
}

output "voice_ai_container_registry_name" {
  description = "Azure Container Registry used for the voice media bridge image."
  value       = azurerm_container_registry.voice_ai.name
}

output "voice_ai_media_container_app_name" {
  description = "Name of the Azure Container App hosting the media WebSocket bridge."
  value       = azurerm_container_app.voice_ai.name
}

output "voice_ai_media_image_repository" {
  description = "Repository URI for the media bridge container image."
  value       = "${azurerm_container_registry.voice_ai.login_server}/voice-media-bridge"
}

output "voice_ai_media_stream_url" {
  description = "Secure WebSocket endpoint Twilio Media Streams connects to."
  value       = "wss://${azurerm_container_app.voice_ai.ingress[0].fqdn}/media-stream"
}
