---
name: terraform-provider-reference
description: Use when creating, reviewing, or troubleshooting Terraform resources and data sources from the Cloudflare, AzureRM, or AzureAD providers in this repository.
---

# Terraform provider reference

Use the checked-in provider pages in [`docs/providers/`](../../../docs/providers/) as the first reference for resource and data-source arguments, required fields, computed attributes, import formats, and examples.

## Provider docs

- Cloudflare resources: `docs/providers/cloudflare/resources/`; data sources: `docs/providers/cloudflare/data-sources/`.
- AzureRM resources: `docs/providers/azurerm/resources/`; data sources: `docs/providers/azurerm/data-sources/`.
- AzureAD resources: `docs/providers/azuread/resources/`; data sources: `docs/providers/azuread/data-sources/`.
- [`docs/providers/_index.json`](../../../docs/providers/_index.json) records upstream repositories, source refs, and page counts.

Find a page by provider type name (for example, `cloudflare_zero_trust_tunnel_cloudflared.md` or `azurerm_linux_virtual_machine.md`). Check the matching data-source directory for `data` blocks.

## Applying the reference

1. Read the relevant provider page and inspect the current configuration and `.terraform.lock.hcl` before editing. The root module currently constrains Cloudflare to major version 5, AzureAD to major version 3, and AzureRM to major version 5.
2. Match arguments and examples to the selected provider version where possible. The saved pages are generated from upstream `main`; when details conflict with the version selected in the lock file, verify against that provider release's docs before relying on the newer behavior.
3. Preserve the repository's existing naming and security conventions. Treat examples as reference material, not as configuration to copy wholesale.
4. For infrastructure changes, explain the relevant resource or data-source effect and review a plan for replacements, access changes, network exposure, and cost when credentials and backend configuration permit.

## Refreshing the pages

Run `./scripts/export-provider-docs.ps1` from the repository root. It fetches the upstream GitHub source archives and writes one Markdown file per resource and data source under `docs/providers/`. Use `-Providers cloudflare,azurerm,azuread` or `-Ref <branch>` to select a subset or source branch.
