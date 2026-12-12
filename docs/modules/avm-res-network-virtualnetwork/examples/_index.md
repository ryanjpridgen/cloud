# avm-res-network-virtualnetwork examples

Each top-level folder is a separate use-case example. Read and adapt one example at a time; do not combine configurations across folders without checking their assumptions. Original folder names and paths distinguish the examples. The root-level support-files group is not a standalone scenario.

## (root-level support files; not a standalone scenario)

- `examples/.terraform-docs.yml`

## complete

Complete example for Azure Virtual Network module

- `examples/complete/main.tf`
- `examples/complete/outputs.tf`
- `examples/complete/README.md`
- `examples/complete/region_selection.tf`
- `examples/complete/variables.tf`
- `examples/complete/_footer.md`
- `examples/complete/_header.md`

## default

Simple example for the Azure Virtual Network module

- `examples/default/main.tf`
- `examples/default/README.md`
- `examples/default/region_selection.tf`
- `examples/default/variables.tf`
- `examples/default/_footer.md`
- `examples/default/_header.md`

## existing_vnet_ipam_subnets

Adding IPAM Subnets to Existing Virtual Networks

- `examples/existing_vnet_ipam_subnets/main.tf`
- `examples/existing_vnet_ipam_subnets/outputs.tf`
- `examples/existing_vnet_ipam_subnets/README.md`
- `examples/existing_vnet_ipam_subnets/region_selection.tf`
- `examples/existing_vnet_ipam_subnets/variables.tf`
- `examples/existing_vnet_ipam_subnets/_footer.md`
- `examples/existing_vnet_ipam_subnets/_header.md`

## existing_vnet_peering

Example of Virtual Network peering with pre-existing virtual networks

- `examples/existing_vnet_peering/main.tf`
- `examples/existing_vnet_peering/README.md`
- `examples/existing_vnet_peering/region_selection.tf`
- `examples/existing_vnet_peering/variables.tf`
- `examples/existing_vnet_peering/_footer.md`
- `examples/existing_vnet_peering/_header.md`

## existing_vnet_peering_sync_address_space

Example of Virtual Network peering with pre-existing virtual networks an sync remote address space

- `examples/existing_vnet_peering_sync_address_space/main.tf`
- `examples/existing_vnet_peering_sync_address_space/outputs.tf`
- `examples/existing_vnet_peering_sync_address_space/README.md`
- `examples/existing_vnet_peering_sync_address_space/region_selection.tf`
- `examples/existing_vnet_peering_sync_address_space/variables.tf`
- `examples/existing_vnet_peering_sync_address_space/_footer.md`
- `examples/existing_vnet_peering_sync_address_space/_header.md`

## existing_vnet_subnets

Example of Subnets with pre-existing virtual networks

- `examples/existing_vnet_subnets/main.tf`
- `examples/existing_vnet_subnets/README.md`
- `examples/existing_vnet_subnets/region_selection.tf`
- `examples/existing_vnet_subnets/variables.tf`
- `examples/existing_vnet_subnets/_footer.md`
- `examples/existing_vnet_subnets/_header.md`

## ipam_basic

IPAM Basic Example

- `examples/ipam_basic/main.tf`
- `examples/ipam_basic/outputs.tf`
- `examples/ipam_basic/README.md`
- `examples/ipam_basic/region_selection.tf`
- `examples/ipam_basic/variables.tf`
- `examples/ipam_basic/_footer.md`
- `examples/ipam_basic/_header.md`

## ipam_vnet_only

IPAM VNet Only Example

- `examples/ipam_vnet_only/main.tf`
- `examples/ipam_vnet_only/README.md`
- `examples/ipam_vnet_only/region_selection.tf`
- `examples/ipam_vnet_only/variables.tf`
- `examples/ipam_vnet_only/_footer.md`
- `examples/ipam_vnet_only/_header.md`

## legacy_address_prefix

Example of using teh singular address prefix on a subnet

- `examples/legacy_address_prefix/main.tf`
- `examples/legacy_address_prefix/README.md`
- `examples/legacy_address_prefix/region_selection.tf`
- `examples/legacy_address_prefix/variables.tf`
- `examples/legacy_address_prefix/_footer.md`
- `examples/legacy_address_prefix/_header.md`

## new_route

Example of creating route tables and associating them with subnets

- `examples/new_route/main.tf`
- `examples/new_route/README.md`
- `examples/new_route/region_selection.tf`
- `examples/new_route/variables.tf`
- `examples/new_route/_footer.md`
- `examples/new_route/_header.md`

## new_security_rule

Example of associating Network Security Groups with Azure Virtual Network subnet

- `examples/new_security_rule/main.tf`
- `examples/new_security_rule/README.md`
- `examples/new_security_rule/region_selection.tf`
- `examples/new_security_rule/variables.tf`
- `examples/new_security_rule/_footer.md`
- `examples/new_security_rule/_header.md`

## peer_only_specified_address_spaces

Peer only specified address spaces example for Azure Virtual Network module

- `examples/peer_only_specified_address_spaces/main.tf`
- `examples/peer_only_specified_address_spaces/outputs.tf`
- `examples/peer_only_specified_address_spaces/prerequisites.tf`
- `examples/peer_only_specified_address_spaces/README.md`
- `examples/peer_only_specified_address_spaces/region_selection.tf`
- `examples/peer_only_specified_address_spaces/variables.tf`
- `examples/peer_only_specified_address_spaces/_footer.md`
- `examples/peer_only_specified_address_spaces/_header.md`

## peer_only_specified_subnets

Peer only specified subnets example for Azure Virtual Network module

- `examples/peer_only_specified_subnets/main.tf`
- `examples/peer_only_specified_subnets/outputs.tf`
- `examples/peer_only_specified_subnets/prerequisites.tf`
- `examples/peer_only_specified_subnets/README.md`
- `examples/peer_only_specified_subnets/region_selection.tf`
- `examples/peer_only_specified_subnets/variables.tf`
- `examples/peer_only_specified_subnets/_footer.md`
- `examples/peer_only_specified_subnets/_header.md`

## service_endpoints

Service Endpoints Example

- `examples/service_endpoints/main.tf`
- `examples/service_endpoints/README.md`
- `examples/service_endpoints/region_selection.tf`
- `examples/service_endpoints/variables.tf`
- `examples/service_endpoints/_footer.md`
- `examples/service_endpoints/_header.md`

## with_network_interface

Example with network interface

- `examples/with_network_interface/main.tf`
- `examples/with_network_interface/README.md`
- `examples/with_network_interface/region_selection.tf`
- `examples/with_network_interface/variables.tf`
- `examples/with_network_interface/_footer.md`
- `examples/with_network_interface/_header.md`

