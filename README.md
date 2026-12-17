# Azure and Cloudflare Zero Trust Infrastructure

This Terraform root module builds an Azure network and virtual machines integrated with Cloudflare Zero Trust and Microsoft Entra ID. It uses Azure Verified Modules (AVMs) for the virtual network and virtual machines.

## What it manages

- **Azure networking:** a resource group, Network Manager and IPAM pool, a virtual network with `zerotrust` and `escritorio` subnets, network security groups, a public IP prefix, and public IP addresses.
- **Cloudflare Zero Trust:** organization settings, Entra identity provider and WARP enrollment, Gateway configuration, a Cloudflare Tunnel, and a route to the Azure virtual network.
- **Virtual machines:** an Ubuntu VM that runs `cloudflared`, and a Windows 11 VM with a system assigned identity and the Entra ID login extension. The Windows VM also has a daily shutdown schedule.
- **Microsoft Entra ID:** an application and Microsoft Graph permissions used by the Cloudflare identity provider.
- **Telephone voice AI:** a Linux Python Flex Consumption Function validates Twilio call webhooks, and a Python WebSocket bridge on Azure Container Apps streams audio between Twilio and OpenAI Realtime.

## Telephone voice AI

The voice service is intentionally limited to conversation. The Function returns TwiML for incoming calls and signs the call metadata; the Container App validates that signature and runs one asynchronous Twilio/OpenAI WebSocket pair per call. Audio streams use G.711 μ-law (PCMU), with concurrent receive/send loops per connection and Container Apps scaling from zero based on active HTTP requests. The Realtime session has no tools and makes no calls to Azure resources.

Azure Functions Flex Consumption has no always-ready instances configured. The media bridge uses the Container Apps Consumption workload profile with `min_replicas = 0`; Azure Container Registry uses its Basic SKU, which has a separate registry charge. Container Apps logs stream without a Log Analytics workspace.

The Twilio webhook URL is available as the Terraform output `voice_ai_incoming_call_webhook`. Configure the Voice webhook for the Twilio number to send `POST` requests to that URL. The current handler accepts Mexico E.164 caller numbers (`+52` plus ten digits) and responds in Spanish. Add these GitHub Actions secrets before deploying:

| Secret | Used by |
| --- | --- |
| `OPENAI_API_KEY` | OpenAI Realtime connection in the media bridge. |
| `TWILIO_AUTH_TOKEN` | Validation of signed Twilio webhooks. |

The main workflow applies Terraform, builds the media bridge image in ACR, updates the Container App, and publishes the Python Function. The `voice_ai_media_stream_url` and `voice_ai_media_image_repository` outputs are provided for configuration and troubleshooting.

### Independent local verification

The bridge has a standalone test that mocks the OpenAI WebSocket and checks audio in both directions without Azure Storage, Azure tools, Twilio credentials, or an OpenAI API key:

```powershell
cd services/voice-media-bridge
python -m pip install -r requirements-test.txt
python -m unittest -v test_main.py
```

For a live local call, start the Function with `func start` from `functions/telephone-voice-ai`, run the bridge with `uvicorn main:app --host 0.0.0.0 --port 8080` from `services/voice-media-bridge`, and expose both HTTPS/WebSocket endpoints to Twilio using a development tunnel. Set `TWILIO_AUTH_TOKEN`, `VOICE_SESSION_SIGNING_KEY`, and `VOICE_MEDIA_STREAM_URL` in the local Function settings; set `OPENAI_API_KEY` and the same `VOICE_SESSION_SIGNING_KEY` for the bridge. The Function's storage remains private and is used only by the Functions runtime.

Flex Consumption uses Blob package deployment and does not use an Azure Files content share. Microsoft documents `WEBSITE_CONTENTSHARE` as replaced by Flex deployment configuration, and `vnetContentShareEnabled` as not used by Flex Consumption. Therefore no content share or `vnetContentShareEnabled` setting is configured for this Function App; the Function deployment container is created before the app.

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
| `voice_ai_openai_api_key` | Voice runtime | Sensitive OpenAI API key passed to the Container App as a secret. |
| `voice_ai_twilio_auth_token` | Voice runtime | Sensitive Twilio auth token used to validate inbound call signatures. |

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

## GitHub Actions

The workflows use OIDC for Azure sign in and Azure Blob state. Configure the variables and secrets listed in the workflow files in the repository’s GitHub settings.

- Pull requests targeting `main` run `terraform plan` using the PR Azure client ID and read only Cloudflare token. See [`.github/workflows/terraform-plan.yml`](.github/workflows/terraform-plan.yml).
- Pushes to `main` run a plan and then automatically apply the saved plan. The workflow uses the production Azure client ID, Cloudflare API token, and Tunnel token. See [`.github/workflows/terraform.yml`](.github/workflows/terraform.yml).

The workflows expect these repository variables: `ARM_CLIENT_ID`, `ARM_CLIENT_ID_PR`, `ARM_TENANT_ID`, `ARM_SUBSCRIPTION_ID`, `TFSTATE_RESOURCE_GROUP`, `TFSTATE_STORAGE_ACCOUNT`, `TFSTATE_CONTAINER`, and `SSH_PUBLIC_KEY`. They also use the secrets `ARM_ACCESS_KEY`, `CLOUDFLARE_READ_ONLY_API_TOKEN`, `CLOUDFLARE_API_TOKEN`, `CLOUDFLARED_TUNNEL_TOKEN_AZURE`, `OPENAI_API_KEY`, and `TWILIO_AUTH_TOKEN` in the corresponding workflow.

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
