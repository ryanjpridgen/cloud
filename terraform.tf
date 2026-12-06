terraform {
  required_providers {
    cloudflare = {
        source = "cloudflare/cloudflare"
        version = "~> 5"
    }
  }

  cloud {
    organization = "pridgen"

    workspaces {
        name = "zaridias"
        project = "cloud"
    }
  }
}

provider "cloudflare" {}

data "cloudflare_account" "primary" {
  filter = {
    name = "ryanjpridgen"
  }
}

resource "cloudflare_zone" "zaridias" {
  name = "zaridias.com"
  account = {
    id = data.cloudflare_account.primary.account_id
  }
}
