# Azure and Cloudflare Zero Trust Infrastructure

This Terraform root module builds an Azure network and virtual machines integrated with Cloudflare Zero Trust and Microsoft Entra ID. It uses Azure Verified Modules (AVMs) for the virtual network and virtual machines.

## What it manages

- **Azure networking:** a resource group, Network Manager and IPAM pool, a virtual network with `zerotrust` and `escritorio` subnets, network security groups, and a shared NAT Gateway with a dedicated public IP for outbound traffic.
- **Cloudflare Zero Trust:** organization settings, Entra identity provider and WARP enrollment, Gateway configuration, a Cloudflare Tunnel, and a route to the Azure virtual network.
- **Virtual machines:** an Ubuntu VM that runs `cloudflared`, and a Windows 11 VM with a system assigned identity and the Entra ID login extension. The Windows VM also has a daily shutdown schedule.
- **Microsoft Entra ID:** an application and Microsoft Graph permissions used by the Cloudflare identity provider.

The configuration is in [`terraform.tf`](terraform.tf); input variables are in [`variables.tf`](variables.tf). Resource names, locations, and much of the network policy are currently defined directly in the configuration.

## Requirements

- Terraform `1.17.x` (the root module requires `~> 1.17.0`).
- Azure subscription and tenant access with permission to manage the resources in this configuration and the Azure Blob state backend.
- Azure authentication through OIDC for CI. Local Terraform runs need Azure credentials and access to the configured backend.
- Cloudflare API token with permissions for the configured account, zone, Zero Trust, Gateway, and Tunnel resources.
- An SSH public key for the Linux virtual machine.
- A Cloudflare Tunnel token for the `cloudflared` installation.

## Inputs

| Variable | Required | Description |
| --- | --- | --- |
| `ssh_public_key` | Yes | Public SSH key installed on the Linux VM. |
| `cloudflared_tunnel_token_azure` | Operationally required | Sensitive Tunnel token passed to the Linux VM during installation. Its Terraform default is a placeholder (`.`); supply a real token for deployment. |
| `cloudflared_release` | No | URL of the Linux `cloudflared` package to install. Defaults to the release URL in `variables.tf`. |

Supply inputs through environment variables such as `TF_VAR_ssh_public_key` and `TF_VAR_cloudflared_tunnel_token_azure`, or through an approved secret store. Do not commit credentials, private keys, populated `.tfvars` files, Terraform state, or saved plans.

## Remote state and initialization

The root module uses the Azure Blob backend with OIDC and Entra authentication. Backend coordinates are supplied at initialization rather than committed to the configuration. In CI, set the repository variables `TFSTATE_RESOURCE_GROUP`, `TFSTATE_STORAGE_ACCOUNT`, and `TFSTATE_CONTAINER`; the state key is `cloud.tfstate`.

For a local checkout, initialize with the coordinates for the authorized state account:

```sh
terraform init \
  -backend-config="resource_group_name=<state-resource-group>" \
  -backend-config="storage_account_name=<state-storage-account>" \
  -backend-config="container_name=<state-container>" \
  -backend-config="key=cloud.tfstate"
```

Then review configuration and the proposed changes:

```sh
terraform fmt -check -recursive
terraform validate
terraform plan
```

A plan requires valid Azure and Cloudflare credentials. Review changes to resource replacement, identity permissions, network access, and cost before deployment. Avoid running `terraform apply` casually from a local checkout.

## Tests

The Terraform test suite uses mocked providers, so it can validate the network configuration without Azure or Cloudflare credentials or access to remote state:

```sh
terraform init -backend=false
terraform test
```

The network test checks that both VM subnets use the shared NAT Gateway, default outbound access stays disabled, VM public IPs are absent, and RDP remains limited to VNet sources. GitHub Actions runs this suite before initializing the Azure Blob backend.

## GitHub Actions

The workflows use OIDC for Azure sign in and Azure Blob state. Configure the variables and secrets listed in the workflow files in the repository’s GitHub settings.

- Pull requests targeting `main` run `terraform plan` using the PR Azure client ID and read only Cloudflare token. See [`.github/workflows/terraform-plan.yml`](.github/workflows/terraform-plan.yml).
- Pushes to `main` run a plan and then automatically apply the saved plan. The workflow uses the production Azure client ID, Cloudflare API token, and Tunnel token. See [`.github/workflows/terraform.yml`](.github/workflows/terraform.yml).

The workflows expect these repository variables: `ARM_CLIENT_ID`, `ARM_CLIENT_ID_PR`, `ARM_TENANT_ID`, `ARM_SUBSCRIPTION_ID`, `TFSTATE_RESOURCE_GROUP`, `TFSTATE_STORAGE_ACCOUNT`, `TFSTATE_CONTAINER`, and `SSH_PUBLIC_KEY`. They also use the secrets `ARM_ACCESS_KEY`, `CLOUDFLARE_READ_ONLY_API_TOKEN`, `CLOUDFLARE_API_TOKEN`, and `CLOUDFLARED_TUNNEL_TOKEN_AZURE` in the corresponding workflow.

## Provider and module references

Generated provider pages are saved under [`docs/providers/`](docs/providers/), grouped by provider and then resources or data sources. They are exported from upstream `main`, so check the selected provider versions in [`.terraform.lock.hcl`](.terraform.lock.hcl) when version specific behavior matters.

The two AVMs used by this configuration are:

| Module | Resolved version | Use |
| --- | --- | --- |
| [`avm-res-network-virtualnetwork`](docs/modules/avm-res-network-virtualnetwork/) | `0.23.0` | Creates the virtual network and subnets. |
| [`avm-res-compute-virtualmachine`](docs/modules/avm-res-compute-virtualmachine/) | `0.22.1` | Creates the Linux tunnel VM and Windows VM. |

Module READMEs summarize usage, while each module’s `variables.tf` contains detailed input definitions. The [module index](docs/modules/_index.json) links source versions and counts. Consult each module’s [`examples/_index.md`](docs/modules/avm-res-network-virtualnetwork/examples/_index.md) or [`examples/_index.md`](docs/modules/avm-res-compute-virtualmachine/examples/_index.md) to choose a distinct use case; keep configurations from separate example folders distinct.

Refresh provider and module references with:

```powershell
./scripts/export-provider-docs.ps1
```

To refresh module references only, run:

```powershell
./scripts/export-provider-docs.ps1 -ModuleOnly
```
