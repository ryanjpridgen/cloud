---
name: terraform-provider-reference
description: Use when creating, reviewing, or troubleshooting Terraform provider resources, data sources, or AVM modules used in this repository.
---

# Terraform provider reference

Use the checked-in provider pages in [`docs/providers/`](../../../docs/providers/) as the first reference for resource and data-source arguments, required fields, computed attributes, import formats, and examples.

## Provider docs

- Cloudflare resources: `docs/providers/cloudflare/resources/`; data sources: `docs/providers/cloudflare/data-sources/`.
- AzureRM resources: `docs/providers/azurerm/resources/`; data sources: `docs/providers/azurerm/data-sources/`.
- AzureAD resources: `docs/providers/azuread/resources/`; data sources: `docs/providers/azuread/data-sources/`.
- [`docs/providers/_index.json`](../../../docs/providers/_index.json) records upstream repositories, source refs, and page counts.

## Module docs

Two Azure Verified Modules are used here: [`avm-res-network-virtualnetwork`](../../../docs/modules/avm-res-network-virtualnetwork/) and [`avm-res-compute-virtualmachine`](../../../docs/modules/avm-res-compute-virtualmachine/). The Virtual Machine module is instantiated twice, for Linux and Windows. [`docs/modules/_index.json`](../../../docs/modules/_index.json) records the resolved versions and exported examples.

Module READMEs provide overview and usage guidance; `variables.tf` gives the detailed input types, defaults, validation, and descriptions. When a parameter description is broad or unclear, use that module's [`examples/_index.md`](../../../docs/modules/avm-res-network-virtualnetwork/examples/_index.md) to select a distinct use case, then read only that example's folder. The Compute Virtual Machine module has its own equivalent index. Preserve the example boundaries and adapt assumptions to this repository rather than combining examples mechanically.

Find a page by provider type name (for example, `cloudflare_zero_trust_tunnel_cloudflared.md` or `azurerm_linux_virtual_machine.md`). Check the matching data-source directory for `data` blocks.

## Applying the reference

1. Read the relevant provider page and inspect the current configuration and `.terraform.lock.hcl` before editing. The root module currently constrains Cloudflare to major version 5, AzureAD to major version 3, and AzureRM to major version 5.
2. Match arguments and examples to the selected provider version where possible. The saved pages are generated from upstream `main`; when details conflict with the version selected in the lock file, verify against that provider release's docs before relying on the newer behavior.
3. Preserve the repository's existing naming and security conventions. Treat examples as reference material, not as configuration to copy wholesale.
4. For infrastructure changes, explain the relevant resource or data-source effect and review a plan for replacements, access changes, network exposure, and cost when credentials and backend configuration permit.

## Refreshing the pages

Run `./scripts/export-provider-docs.ps1` from the repository root to refresh provider pages and the two module references. Module versions are read from `.terraform/modules/modules.json` when available; otherwise the script uses the versions recorded in its module catalog. Use `-ModuleOnly` to refresh only module references, or `-Providers cloudflare,azurerm,azuread` and `-Ref <branch>` to select provider pages or their source branch.
