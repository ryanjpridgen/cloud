mock_provider "azapi" {
  mock_data "azapi_client_config" {
    defaults = {
      subscription_id          = "00000000-0000-0000-0000-000000000003"
      tenant_id                = "00000000-0000-0000-0000-000000000004"
      subscription_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000003"
    }
  }
}
mock_provider "azurerm" {}
mock_provider "cloudflare" {
  mock_data "cloudflare_account" {
    defaults = {
      id = "00000000000000000000000000000001"
    }
  }

  mock_data "cloudflare_zone" {
    defaults = {
      id = "00000000000000000000000000000002"
    }
  }
}

mock_provider "azuread" {
  mock_data "azuread_application_published_app_ids" {
    defaults = {
      result = {
        MicrosoftGraph = "00000003-0000-0000-c000-000000000000"
      }
    }
  }

  mock_data "azuread_service_principal" {
    defaults = {
      oauth2_permission_scope_ids = {
        email                  = "00000000-0000-0000-0000-000000000001"
        offline_access         = "00000000-0000-0000-0000-000000000002"
        openid                 = "00000000-0000-0000-0000-000000000003"
        profile                = "00000000-0000-0000-0000-000000000004"
        "User.Read"            = "00000000-0000-0000-0000-000000000005"
        "Directory.Read.All"   = "00000000-0000-0000-0000-000000000006"
        "GroupMember.Read.All" = "00000000-0000-0000-0000-000000000007"
      }
    }
  }
}
mock_provider "random" {}
mock_provider "time" {}
mock_provider "tls" {}

run "nat_gateway_provides_subnet_egress" {
  command = plan

  override_resource {
    target = azurerm_nat_gateway.network
    values = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000003/resourceGroups/network/providers/Microsoft.Network/natGateways/cloud-network-nat-gateway"
    }
    override_during = plan
  }

  override_resource {
    target = azurerm_public_ip.nat_gateway
    values = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000003/resourceGroups/network/providers/Microsoft.Network/publicIPAddresses/cloud-network-nat-ip"
    }
    override_during = plan
  }

  override_data {
    target = data.azurerm_subscription.this
    values = {
      id              = "/subscriptions/00000000-0000-0000-0000-000000000003"
      subscription_id = "00000000-0000-0000-0000-000000000003"
      tenant_id       = "00000000-0000-0000-0000-000000000004"
    }
  }

  variables {
    ssh_public_key = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIEv+vOuaYxd7z2BAKwM+JILvh4MVpizc0F3MTR2dt2Qe terraform-test"
  }

  assert {
    condition     = azurerm_nat_gateway.network.sku_name == "Standard"
    error_message = "The shared NAT Gateway must use the Standard SKU."
  }

  assert {
    condition     = azurerm_public_ip.nat_gateway.sku == "Standard" && azurerm_public_ip.nat_gateway.allocation_method == "Static"
    error_message = "The NAT Gateway must use a static Standard public IP."
  }

  assert {
    condition     = azurerm_nat_gateway_public_ip_association.network.nat_gateway_id == azurerm_nat_gateway.network.id && azurerm_nat_gateway_public_ip_association.network.public_ip_address_id == azurerm_public_ip.nat_gateway.id
    error_message = "The NAT Gateway must be associated with its dedicated public IP."
  }

  assert {
    condition = alltrue([
      for subnet in ["zerotrust", "escritorio"] :
      module.avm-res-network-virtualnetwork.subnets[subnet].resource.body.properties.natGateway.id == azurerm_nat_gateway.network.id
    ])
    error_message = "Both VM subnets must use the shared NAT Gateway."
  }

  assert {
    condition = alltrue([
      for subnet in ["zerotrust", "escritorio"] :
      module.avm-res-network-virtualnetwork.subnets[subnet].resource.body.properties.defaultOutboundAccess == false
    ])
    error_message = "Both subnets must keep default outbound access disabled while using NAT Gateway."
  }

  assert {
    condition     = length(module.virtual_machine.public_ips) == 0 && length(module.win11_vm.public_ips) == 0
    error_message = "VM network interfaces must not create or attach VM public IPs."
  }

  assert {
    condition = anytrue([
      for rule in azurerm_network_security_group.seguridad_escritorio.security_rule :
      rule.name == "RDP" && rule.direction == "Inbound" && rule.access == "Allow" && rule.source_address_prefix == "VirtualNetwork"
    ])
    error_message = "RDP must remain allowed only from the VNet."
  }
}
