terraform {
  required_providers {
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 5"
    }
    azapi = {
      source  = "azure/azapi"
      version = "~> 2.14.0"
    }
    azuread = {
      source  = "hashicorp/azuread"
      version = "~> 3"
    }
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 5"
    }
  }

  backend "azurerm" {
    use_oidc         = true
    use_azuread_auth = true
  }

  required_version = "~> 1.17.0"
}

provider "random" {}

provider "cloudflare" {}

provider "azuread" {}

provider "azurerm" {
  features {}
}

data "cloudflare_account" "primary" {
  filter = {
    name = "ryanjpridgen"
  }
}

data "cloudflare_zone" "zaridias" {
  filter = {
    name = "zaridias.com"
    account = {
      id = data.cloudflare_account.primary.account_id
    }
  }
}

data "cloudflare_worker" "dashboard" {
  account_id = data.cloudflare_account.primary.account_id
  worker_id  = "dashboard"
}

data "cloudflare_worker_version" "dashboard_latest" {
  account_id = data.cloudflare_account.primary.account_id
  worker_id  = data.cloudflare_worker.dashboard.id
  version_id = "latest"
  include    = "modules"
}

data "azuread_client_config" "current" {}

data "azurerm_subscription" "this" {}

data "azuread_application_published_app_ids" "well_known" {}

locals {
  microsoftGraphClientId = data.azuread_application_published_app_ids.well_known.result["MicrosoftGraph"]
  microsoftGraphOauthIds = data.azuread_service_principal.msgraph.oauth2_permission_scope_ids
}

data "azuread_service_principal" "msgraph" {
  client_id = local.microsoftGraphClientId
}

resource "azuread_application" "cloudflare" {
  display_name = "Cloudflare Zero Trust"

  web {
    redirect_uris = ["https://${cloudflare_zero_trust_organization.zaridias.auth_domain}/cdn-cgi/access/callback"]
  }
}

resource "azuread_application_api_access" "cloudflare" {
  application_id = azuread_application.cloudflare.id
  api_client_id  = local.microsoftGraphClientId
  scope_ids = [
    local.microsoftGraphOauthIds["email"],
    local.microsoftGraphOauthIds["offline_access"],
    local.microsoftGraphOauthIds["openid"],
    local.microsoftGraphOauthIds["profile"],
    local.microsoftGraphOauthIds["User.Read"],
    local.microsoftGraphOauthIds["Directory.Read.All"],
    local.microsoftGraphOauthIds["GroupMember.Read.All"]
  ]
}

resource "azuread_application_password" "cloudflare" {
  application_id = azuread_application.cloudflare.id
}

resource "azurerm_resource_group" "network" {
  name     = "network"
  location = "East US"
}

resource "azurerm_network_manager" "network" {
  name                = "avnm-network"
  location            = azurerm_resource_group.network.location
  resource_group_name = azurerm_resource_group.network.name
  scope {
    subscription_ids = [data.azurerm_subscription.this.id]
  }
  scope_accesses = ["Connectivity", "SecurityAdmin"]
}

resource "azurerm_public_ip" "zerotrust_tunnel" {
  name                = "cloudflare-cloud-tunnel-ip"
  location            = azurerm_resource_group.network.location
  resource_group_name = azurerm_resource_group.network.name
  allocation_method   = "Static"
  sku                 = "Standard"
}

resource "azurerm_network_manager_ipam_pool" "network" {
  name               = "ip-pool-network"
  location           = azurerm_resource_group.network.location
  network_manager_id = azurerm_network_manager.network.id
  address_prefixes   = ["10.0.0.0/8"]
}

resource "azurerm_network_security_group" "zero_trust" {
  name                = "zerotrust"
  location            = azurerm_resource_group.network.location
  resource_group_name = azurerm_resource_group.network.name

  dynamic "security_rule" {
    for_each = ["Udp", "Tcp"]
    content {
      name   = "${security_rule.value}AllowCloudflareIPv4"
      access = "Allow"
      destination_address_prefixes = [
        "198.41.192.167/32",
        "198.41.192.67/32",
        "198.41.192.57/32",
        "198.41.192.107/32",
        "198.41.192.27/32",
        "198.41.192.7/32",
        "198.41.192.227/32",
        "198.41.192.47/32",
        "198.41.192.37/32",
        "198.41.192.77/32",
        "198.41.200.13/32",
        "198.41.200.193/32",
        "198.41.200.33/32",
        "198.41.200.233/32",
        "198.41.200.53/32",
        "198.41.200.63/32",
        "198.41.200.113/32",
        "198.41.200.73/32",
        "198.41.200.43/32",
        "198.41.200.23/32",
        "198.41.218.1/32",
        "198.41.218.2/32",
        "198.41.218.3/32",
        "198.41.218.4/32",
        "198.41.218.5/32",
        "198.41.218.6/32",
        "198.41.218.7/32",
        "198.41.218.8/32",
        "198.41.218.9/32",
        "198.41.218.10/32",
        "198.41.219.1/32",
        "198.41.219.2/32",
        "198.41.219.3/32",
        "198.41.219.4/32",
        "198.41.219.5/32",
        "198.41.219.6/32",
        "198.41.219.7/32",
        "198.41.219.8/32",
        "198.41.219.9/32",
        "198.41.219.10/32"
      ]
      destination_port_range = "7844"
      direction              = "Outbound"
      priority               = security_rule.value == "Tcp" ? 100 : 200
      protocol               = security_rule.value
      source_address_prefix  = "VirtualNetwork"
      source_port_range      = "*"
    }
  }

  dynamic "security_rule" {
    for_each = ["Udp", "Tcp"]
    content {
      name   = "${security_rule.value}AllowCloudflareIPv6"
      access = "Allow"
      destination_address_prefixes = [
        "2606:4700:a0::1/128",
        "2606:4700:a0::2/128",
        "2606:4700:a0::3/128",
        "2606:4700:a0::4/128",
        "2606:4700:a0::5/128",
        "2606:4700:a0::6/128",
        "2606:4700:a0::7/128",
        "2606:4700:a0::8/128",
        "2606:4700:a0::9/128",
        "2606:4700:a0::10/128",
        "2606:4700:a8::1/128",
        "2606:4700:a8::2/128",
        "2606:4700:a8::3/128",
        "2606:4700:a8::4/128",
        "2606:4700:a8::5/128",
        "2606:4700:a8::6/128",
        "2606:4700:a8::7/128",
        "2606:4700:a8::8/128",
        "2606:4700:a8::9/128",
        "2606:4700:a8::10/128",
        "2606:4700:a1::1/128",
        "2606:4700:a1::2/128",
        "2606:4700:a1::3/128",
        "2606:4700:a1::4/128",
        "2606:4700:a1::5/128",
        "2606:4700:a1::6/128",
        "2606:4700:a1::7/128",
        "2606:4700:a1::8/128",
        "2606:4700:a1::9/128",
        "2606:4700:a1::10/128",
        "2606:4700:a9::1/128",
        "2606:4700:a9::2/128",
        "2606:4700:a9::3/128",
        "2606:4700:a9::4/128",
        "2606:4700:a9::5/128",
        "2606:4700:a9::6/128",
        "2606:4700:a9::7/128",
        "2606:4700:a9::8/128",
        "2606:4700:a9::9/128",
        "2606:4700:a9::10/128"
      ]
      destination_port_range = "7844"
      direction              = "Outbound"
      priority               = security_rule.value == "Tcp" ? 300 : 400
      protocol               = security_rule.value
      source_address_prefix  = "VirtualNetwork"
      source_port_range      = "*"
    }
  }

  dynamic "security_rule" {
    for_each = ["Udp", "Tcp"]
    content {
      name                       = "OutboundHTTPS${security_rule.value}Allow"
      access                     = "Allow"
      direction                  = "Outbound"
      protocol                   = security_rule.value
      destination_address_prefix = "Internet"
      destination_port_range     = "443"
      source_address_prefix      = "VirtualNetwork"
      source_port_range          = "*"
      priority                   = security_rule.value == "Tcp" ? 500 : 550
    }
  }

  security_rule {
    name                       = "OutboundHTTPAllow"
    access                     = "Allow"
    direction                  = "Outbound"
    protocol                   = "Tcp"
    destination_address_prefix = "Internet"
    destination_port_range     = "80"
    source_address_prefix      = "VirtualNetwork"
    source_port_range          = "*"
    priority                   = 600
  }

  security_rule {
    name                       = "OutboundDNSAllow"
    access                     = "Allow"
    direction                  = "Outbound"
    protocol                   = "Udp"
    destination_address_prefix = "Internet"
    destination_port_range     = "53"
    source_address_prefix      = "VirtualNetwork"
    source_port_range          = "*"
    priority                   = 700
  }

  security_rule {
    name                       = "OutboundInternetDeny"
    access                     = "Deny"
    direction                  = "Outbound"
    protocol                   = "*"
    destination_address_prefix = "Internet"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    source_port_range          = "*"
    priority                   = 4096
  }
}

resource "azurerm_network_security_group" "seguridad_escritorio" {
  name                = "nsg-escritorio"
  location            = azurerm_resource_group.network.location
  resource_group_name = azurerm_resource_group.network.name

  security_rule {
    name                       = "RDP"
    access                     = "Allow"
    direction                  = "Inbound"
    protocol                   = "Tcp"
    destination_address_prefix = "VirtualNetwork"
    destination_port_range     = "3389"
    source_address_prefix      = "VirtualNetwork"
    source_port_range          = "*"
    priority                   = 100
  }

  dynamic "security_rule" {
    for_each = ["Udp", "Tcp"]
    content {
      name                       = "OutboundHTTPS${security_rule.value}Allow"
      access                     = "Allow"
      direction                  = "Outbound"
      protocol                   = security_rule.value
      destination_address_prefix = "Internet"
      destination_port_range     = "443"
      source_address_prefix      = "VirtualNetwork"
      source_port_range          = "*"
      priority                   = security_rule.value == "Tcp" ? 200 : 250
    }
  }

  security_rule {
    name                       = "OutboundHTTPAllow"
    access                     = "Allow"
    direction                  = "Outbound"
    protocol                   = "Tcp"
    destination_address_prefix = "Internet"
    destination_port_range     = "80"
    source_address_prefix      = "VirtualNetwork"
    source_port_range          = "*"
    priority                   = 300
  }

  security_rule {
    name                       = "OutboundDNSAllow"
    access                     = "Allow"
    direction                  = "Outbound"
    protocol                   = "Udp"
    destination_address_prefix = "Internet"
    destination_port_range     = "53"
    source_address_prefix      = "VirtualNetwork"
    source_port_range          = "*"
    priority                   = 400
  }

  security_rule {
    name                       = "OutboundSSHAllow"
    access                     = "Allow"
    direction                  = "Outbound"
    protocol                   = "Tcp"
    destination_address_prefix = "Internet"
    destination_port_range     = "22"
    source_address_prefix      = "VirtualNetwork"
    source_port_range          = "*"
    priority                   = 500
  }

  security_rule {
    name                       = "OutboundInternetDeny"
    access                     = "Deny"
    direction                  = "Outbound"
    protocol                   = "*"
    destination_address_prefix = "Internet"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    source_port_range          = "*"
    priority                   = 4096
  }
}

module "avm-res-network-virtualnetwork" {
  source  = "Azure/avm-res-network-virtualnetwork/azurerm"
  version = "0.23.0"

  name      = "vnet"
  parent_id = azurerm_resource_group.network.id
  location  = azurerm_resource_group.network.location
  ipam_pools = [{
    id                     = azurerm_network_manager_ipam_pool.network.id
    number_of_ip_addresses = 256
  }]

  subnets = {
    zerotrust = {
      name                            = "vnnet_zerotrust"
      default_outbound_access_enabled = false
      ipam_pools = [{
        pool_id                = azurerm_network_manager_ipam_pool.network.id
        number_of_ip_addresses = 16
      }]
      network_security_group = {
        id = azurerm_network_security_group.zero_trust.id
      }
    }
    escritorio = {
      name                            = "vnet-subnet2-escritorio"
      default_outbound_access_enabled = false
      ipam_pools = [{
        pool_id                = azurerm_network_manager_ipam_pool.network.id
        number_of_ip_addresses = 4
      }]
      network_security_group = {
        id = azurerm_network_security_group.seguridad_escritorio.id
      }
    }
  }
}

resource "cloudflare_zone_setting" "ssl" {
  zone_id    = data.cloudflare_zone.zaridias.zone_id
  setting_id = "ssl"
  value      = "strict"
}

resource "cloudflare_zone_setting" "always_use_https" {
  zone_id    = data.cloudflare_zone.zaridias.zone_id
  setting_id = "always_use_https"
  value      = "on"
}

resource "cloudflare_zone_setting" "tls_1_3" {
  zone_id    = data.cloudflare_zone.zaridias.zone_id
  setting_id = "tls_1_3"
  value      = "zrt"
}

resource "cloudflare_zone_dnssec" "zaridias" {
  zone_id             = data.cloudflare_zone.zaridias.zone_id
  dnssec_multi_signer = false
  dnssec_use_nsec3    = false
  dnssec_presigned    = false
}

resource "cloudflare_zero_trust_organization" "zaridias" {
  account_id                = data.cloudflare_account.primary.account_id
  auth_domain               = "zaridias.cloudflareaccess.com"
  name                      = "Zaridias"
  auto_redirect_to_identity = true
  is_ui_read_only           = true
}

resource "cloudflare_zero_trust_tunnel_cloudflared_virtual_network" "cloud" {
  name               = "cloud"
  account_id         = data.cloudflare_account.primary.account_id
  comment            = "Cloud VNet"
  is_default_network = false
}

resource "cloudflare_dns_record" "rdp" {
  name    = "pc.zaridias.com"
  zone_id = data.cloudflare_zone.zaridias.id
  type    = "A"
  content = "240.0.0.0"
  ttl     = 1
  proxied = true
}

resource "cloudflare_zero_trust_access_infrastructure_target" "rdp-target" {
  account_id = data.cloudflare_account.primary.account_id
  hostname   = cloudflare_dns_record.rdp.name
  ip = {
    ipv4 = {
      ip_addr            = module.win11_vm.network_interfaces["primary"].private_ip_address
      virtual_network_id = cloudflare_zero_trust_tunnel_cloudflared_virtual_network.cloud.id
    }
  }
}

resource "cloudflare_zero_trust_access_policy" "rdp-access" {
  name       = "RDP Web (Allow)"
  decision   = "allow"
  account_id = data.cloudflare_account.primary.account_id

  include = [{
    login_method = {
      id = cloudflare_zero_trust_access_identity_provider.microsoft.id
    }
  }]
}

resource "cloudflare_zero_trust_access_application" "rdp" {
  domain                    = cloudflare_dns_record.rdp.name
  account_id                = data.cloudflare_account.primary.account_id
  type                      = "rdp"
  app_launcher_visible      = true
  auto_redirect_to_identity = true
  session_duration          = "2h"
  destinations = [{
    type = "public"
    uri  = cloudflare_dns_record.rdp.name
  }]
  target_criteria = [{
    port     = 3389
    protocol = "RDP"
    include = {
      target_attributes = {
        hostname = [
          cloudflare_dns_record.rdp.name
        ]
      }
    }
  }]
  allowed_idps = [
    cloudflare_zero_trust_access_identity_provider.microsoft.id
  ]
  policies = [{
    id         = cloudflare_zero_trust_access_policy.rdp-access.id
    precedence = 1
  }]
}

resource "cloudflare_zero_trust_gateway_policy" "infrastructure-target-precedence" {
  account_id  = data.cloudflare_account.primary.id
  name        = "Allow Infrastructure Targets"
  description = "Force allow infrastructure targets (ex. RDP)."
  action      = "allow"
  enabled     = true
  filters     = ["l4"]
  rule_settings = {
    check_session = {
      enforce = false
    }
  }
  precedence = 4
  traffic    = "access.target"
}

resource "cloudflare_zero_trust_gateway_policy" "cloud_vnet_rdp_allow" {
  account_id  = data.cloudflare_account.primary.account_id
  name        = "Allow Cloud VNet RDP"
  description = "Allow RDP traffic to the Cloud virtual network through its tunnel."
  action      = "allow"
  enabled     = true
  filters     = ["l4"]
  precedence  = 5
  traffic     = "vnet.id == \"${cloudflare_zero_trust_tunnel_cloudflared_virtual_network.cloud.id}\" and net.dst.port == 3389 and net.dst.ip in {${tolist(module.avm-res-network-virtualnetwork.address_spaces)[0]}} and offramp.type == \"cloudflare_tunnel\""
}

resource "cloudflare_zero_trust_gateway_policy" "cloud_vnet_internet_block_network" {
  account_id  = data.cloudflare_account.primary.account_id
  name        = "Block Cloud VNet Egress (Network)"
  description = "Block all Gateway-routed network traffic from the Cloud virtual network to the Internet."
  action      = "block"
  enabled     = true
  filters     = ["l4"]
  precedence  = 10
  traffic     = "vnet.id == \"${cloudflare_zero_trust_tunnel_cloudflared_virtual_network.cloud.id}\""
}

resource "cloudflare_zero_trust_access_identity_provider" "microsoft" {
  name    = "Microsoft Entra"
  zone_id = data.cloudflare_zone.zaridias.zone_id
  type    = "azureAD"
  config = {
    client_id     = azuread_application.cloudflare.client_id
    client_secret = azuread_application_password.cloudflare.value
    directory_id  = data.azurerm_subscription.this.tenant_id
    pkce_enabled  = true
  }
}

resource "cloudflare_zero_trust_access_policy" "warp_allow" {
  name       = "Warp Identity Allow"
  decision   = "allow"
  account_id = data.cloudflare_account.primary.account_id

  include = [{
    login_method = {
      id = cloudflare_zero_trust_access_identity_provider.microsoft.id
    }
  }]
}

resource "cloudflare_zero_trust_access_application" "warp" {
  name                      = "WARP Identity Enrollment"
  type                      = "warp"
  account_id                = data.cloudflare_account.primary.account_id
  auto_redirect_to_identity = true
  allowed_idps = [
    cloudflare_zero_trust_access_identity_provider.microsoft.id
  ]
  policies = [{
    id         = cloudflare_zero_trust_access_policy.warp_allow.id
    precedence = 1
  }]
}

resource "cloudflare_zero_trust_device_default_profile" "zaridias" {
  account_id           = data.cloudflare_account.primary.account_id
  tunnel_protocol      = "masque"
  exclude              = []
  allowed_to_leave     = false
  switch_locked        = true
  uninstall_protection = true
  enable_netbt         = false
}

resource "cloudflare_zero_trust_device_settings" "default" {
  account_id                            = data.cloudflare_account.primary.account_id
  disable_for_time                      = 0
  gateway_proxy_enabled                 = true
  gateway_udp_proxy_enabled             = true
  root_certificate_installation_enabled = false
  use_zt_virtual_ip                     = true
}

resource "cloudflare_zero_trust_gateway_certificate" "default" {
  account_id = data.cloudflare_account.primary.account_id
  activate   = true
}

resource "cloudflare_zero_trust_gateway_settings" "default" {
  account_id = data.cloudflare_account.primary.account_id
  settings = {
    activity_log = {
      enabled = true
    }
    protocol_detection = {
      enabled = false
    }
    inspection = {
      mode = "static"
    }
    tls_decrypt = {
      enabled = false
    }
  }
}

resource "cloudflare_zero_trust_tunnel_cloudflared" "azure_cloud_network" {
  name       = "azure"
  account_id = data.cloudflare_account.primary.account_id
  config_src = "cloudflare"
}

resource "cloudflare_zero_trust_tunnel_cloudflared_route" "cloud_vnet" {
  account_id         = data.cloudflare_account.primary.account_id
  virtual_network_id = cloudflare_zero_trust_tunnel_cloudflared_virtual_network.cloud.id
  tunnel_id          = cloudflare_zero_trust_tunnel_cloudflared.azure_cloud_network.id
  network            = tolist(module.avm-res-network-virtualnetwork.address_spaces)[0]
}

resource "cloudflare_connectivity_directory_service" "dashboard" {
  account_id = data.cloudflare_account.primary.account_id
  name       = "dashboard-azure"
  type       = "http"
  http_port  = 80

  host = {
    ipv4 = "10.0.0.0"
    network = {
      tunnel_id = cloudflare_zero_trust_tunnel_cloudflared.azure_cloud_network.id
    }
  }
}

resource "cloudflare_worker_version" "dashboard" {
  account_id = data.cloudflare_account.primary.account_id
  worker_id  = data.cloudflare_worker.dashboard.id

  annotations = {
    workers_message = "Bind dashboard to the Azure HTTP service."
  }

  bindings = concat(
    [
      for binding in data.cloudflare_worker_version.dashboard_latest.bindings : binding
      if binding.name != "AZURE_DASHBOARD"
    ],
    [{
      name       = "AZURE_DASHBOARD"
      service_id = cloudflare_connectivity_directory_service.dashboard.service_id
      type       = "vpc_service"
    }]
  )

  cache_options        = data.cloudflare_worker_version.dashboard_latest.cache_options
  compatibility_date   = data.cloudflare_worker_version.dashboard_latest.compatibility_date
  compatibility_flags  = data.cloudflare_worker_version.dashboard_latest.compatibility_flags
  containers           = data.cloudflare_worker_version.dashboard_latest.containers
  deploy               = true
  exports              = data.cloudflare_worker_version.dashboard_latest.exports
  limits               = data.cloudflare_worker_version.dashboard_latest.limits
  main_module          = data.cloudflare_worker_version.dashboard_latest.main_module
  modules              = data.cloudflare_worker_version.dashboard_latest.modules
  package_dependencies = data.cloudflare_worker_version.dashboard_latest.package_dependencies
  placement            = data.cloudflare_worker_version.dashboard_latest.placement
  usage_model          = data.cloudflare_worker_version.dashboard_latest.usage_model
}

module "virtual_machine" {
  source  = "Azure/avm-res-compute-virtualmachine/azurerm"
  version = "~> 0.22"

  name                = "cloudflare-cloud-tunnel"
  location            = azurerm_resource_group.network.location
  resource_group_name = azurerm_resource_group.network.name
  zone                = "1"

  os_type                    = "Linux"
  sku_size                   = "Standard_F1as_v7"
  encryption_at_host_enabled = false

  account_credentials = {
    admin_credentials = {
      username                           = "ryan"
      ssh_keys                           = [var.ssh_public_key]
      generate_admin_password_or_ssh_key = false
    }
  }

  run_commands = {
    install_cloudflared = {
      name     = "install-cloudflared-002"
      location = azurerm_resource_group.network.location
      script_source = {
        script = <<-EOF
          #!/usr/bin/env bash
          set -euo pipefail

          curl -fsSL "${var.cloudflared_release}" -o /tmp/cloudflared.deb

          dpkg -i /tmp/cloudflared.deb
          rm -f /tmp/cloudflared.deb
          cloudflared service install "$${TUNNEL_TOKEN}"
        EOF
      }
    }
  }

  run_commands_secrets = {
    install_cloudflared = {
      protected_parameters = {
        tunnel_token = {
          name  = "TUNNEL_TOKEN"
          value = var.cloudflared_tunnel_token_azure
        }
      }
    }
  }

  source_image_reference = {
    publisher = "Canonical"
    offer     = "ubuntu-24_04-lts"
    sku       = "server"
    version   = "latest"
  }

  os_disk = {
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
    disk_size_gb         = 30
  }

  network_interfaces = {
    primary = {
      name = "nic-vm-cloudflared-cloud-network"
      ip_configurations = {
        primary = {
          name                          = "ipconfig1"
          private_ip_subnet_resource_id = module.avm-res-network-virtualnetwork.subnets["zerotrust"].resource_id
          public_ip_address_resource_id = azurerm_public_ip.zerotrust_tunnel.id
        }
      }
    }
  }
}

resource "azurerm_public_ip" "escritorio" {
  name                = "escritorio-ip"
  location            = azurerm_resource_group.network.location
  resource_group_name = azurerm_resource_group.network.name
  allocation_method   = "Static"
  sku                 = "Standard"
}

module "win11_vm" {
  source  = "Azure/avm-res-compute-virtualmachine/azurerm"
  version = "~> 0.22"

  name                       = "vm-win11-pro-01"
  location                   = azurerm_resource_group.network.location
  resource_group_name        = azurerm_resource_group.network.name
  encryption_at_host_enabled = false
  os_type                    = "Windows"
  sku_size                   = "Standard_D2as_v7" # Gen2 size recommended for Windows 11
  zone                       = "1"

  os_disk = {
    caching              = "ReadWrite"
    storage_account_type = "Premium_LRS"
    disk_size_gb         = 127
  }

  # 1. Windows 11 Pro Image (24H2 or 25H2; 23H2 Pro reached end of support)
  source_image_reference = {
    publisher = "MicrosoftWindowsDesktop"
    offer     = "windows-11"
    sku       = "win11-24h2-pro"
    version   = "latest"
  }

  # 2. Local credentials (required by Azure API for Windows)
  # Leaving account_credentials empty {} tells AVM to auto-generate a random 
  # password for default user 'azureadmin' so you don't have to manage one.
  account_credentials = {}

  # 3. Enable System-Assigned Managed Identity (required for Entra ID / RBAC login)
  managed_identities = {
    system_assigned = true
  }

  # 4. Install the Entra ID Login Extension for Windows
  extensions = {
    aad_login = {
      name                       = "AADLoginForWindows"
      publisher                  = "Microsoft.Azure.ActiveDirectory"
      type                       = "AADLoginForWindows"
      type_handler_version       = "2.2"
      auto_upgrade_minor_version = true
    }
  }

  # 6. Configure Daily Auto-Shutdown
  shutdown_schedules = {
    daily_shutdown = {
      daily_recurrence_time = "1900" # 7:00 PM in HHmm format
      timezone              = "Eastern Standard Time"
      enabled               = true
      notification_settings = {
        enabled         = true
        time_in_minutes = "30"
        email           = "ryan@zaridias.com"
      }
    }
  }

  network_interfaces = {
    primary = {
      name = "nic-vm-escritorio"
      ip_configurations = {
        primary = {
          name                          = "ipconfig1"
          private_ip_subnet_resource_id = module.avm-res-network-virtualnetwork.subnets["escritorio"].resource_id
          public_ip_address_resource_id = azurerm_public_ip.escritorio.id
        }
      }
    }
  }
}
