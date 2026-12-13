# Repository Guidelines

## Project Structure & Module Organization

This repository is a Terraform root module for Azure networking and virtual machines integrated with Cloudflare Zero Trust and Microsoft Entra ID. Most infrastructure is declared in `terraform.tf`; input variables are in `variables.tf`. `scripts/install-tunnel.tftpl` contains a tunnel installation template but is not currently referenced by the root configuration. GitHub Actions workflows live in `.github/workflows/`: `terraform-plan.yml` plans pull requests, and `terraform.yml` plans and applies pushes to `main`. There is no application source tree, asset directory, or test suite.

## Build, Test, and Development Commands

Run commands from the repository root:

- `terraform init` initializes providers and modules. Supply the Azure Blob backend configuration used by CI when working with remote state.
- `terraform fmt -check -recursive` checks HCL formatting; run `terraform fmt -recursive` to apply formatting.
- `terraform validate` checks configuration after initialization.
- `terraform plan` previews infrastructure changes and requires valid Azure and Cloudflare credentials.

Review plans carefully because this configuration manages live cloud resources. Deployment is automated on pushes to `main`; do not use `terraform apply` casually from a local checkout.

## Coding Style & Naming Conventions

Use standard Terraform HCL formatting (two-space indentation, formatted with `terraform fmt`). Keep resource and variable names descriptive and consistent with existing labels, such as `zero_trust`, `cloud_vnet`, and `ssh_public_key`. Pin module versions and update provider constraints deliberately. Keep `.terraform.lock.hcl` committed; regenerate it through Terraform rather than editing it by hand.

## Testing Guidelines

Terraform's native test framework is used for credential-free configuration tests in `tests/` with mocked providers. Run `terraform init -backend=false` followed by `terraform test`. For infrastructure changes, also run formatting and validation, then inspect `terraform plan` for unintended replacements, access changes, network exposure, and cost impacts. Pull requests targeting `main` run the test suite and an automated plan.

## Commit & Pull Request Guidelines

Recent history uses short, plain commit subjects, usually lowercase (for example, `device gateway exclude` and `security rule update`); some commits include a PR number. Keep subjects concise and focused. Pull requests should explain the infrastructure effect, note relevant resources or security/network changes, and include the plan result or any notable risks. Avoid unrelated changes in the same PR.

## Security & Configuration

Required input `ssh_public_key` and sensitive `cloudflared_tunnel_token_azure` are supplied to CI through `TF_VAR_*`; Azure uses OIDC and Cloudflare uses `CLOUDFLARE_API_TOKEN`. Never commit credentials, private keys, state, plans, or populated `.tfvars` files. The tunnel token variable's default is only a placeholder. Keep secrets in the configured GitHub Secrets store and backend coordinates in repository variables.

## Local Terraform Provider Reference

When working with Cloudflare, AzureRM, or AzureAD resources and data sources, or with the Azure Verified Modules used here, use the repo-local skill at `.agents/skills/terraform-provider-reference/SKILL.md` and the saved references under `docs/providers/` and `docs/modules/`. Module example folders are separate use cases; see each module's `examples/_index.md` before selecting an example. Refresh all references with `scripts/export-provider-docs.ps1`; use `-ModuleOnly` for module-only refreshes. Provider pages track upstream `main`; module exports use the resolved versions in `.terraform/modules/modules.json` when available. Confirm guidance against `.terraform.lock.hcl` and the actual module versions in use.
