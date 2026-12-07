terraform {
  required_providers {
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 5"
    }
  }

  cloud {
    organization = "pridgen"

    workspaces {
      name    = "cloud"
      project = "Zaridias"
    }
  }
}

provider "cloudflare" {}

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

resource "cloudflare_zone_setting" "ssl" {
  zone_id    = data.cloudflare_zone.zaridias.id
  setting_id = "ssl"
  value      = "strict"
}

resource "cloudflare_zone_setting" "https" {
  zone_id    = data.cloudflare_zone.zaridias.id
  setting_id = "always_use_https"
  value      = "on"
}

resource "cloudflare_zone_setting" "https" {
  zone_id    = data.cloudflare_zone.zaridias.id
  setting_id = "always_use_https"
  value      = "on"
}

resource "cloudflare_zone_setting" "tls_1_3" {
  zone_id    = data.cloudflare_zone.zaridias.id
  setting_id = "tls_1_3"
  value      = "zrt"
}

resource "cloudflare_zone_dnssec" "zaridias" {
  zone_id             = data.cloudflare_zone.zaridias.id
  dnssec_multi_signer = false
  dnssec_use_nsec3    = false
  dnssec_presigned    = false
}

