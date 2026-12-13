terraform {
  required_version = "~> 1.12.0"

  required_providers {
    garage = {
      source  = "jkossis/garage"
      version = "1.0.5"
    }

    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "3.2.0"
    }
  }

  backend "s3" {
    bucket       = "pikaro-terraform-state"
    key          = "object-store/terraform.tfstate"
    region       = "eu-central-1"
    use_lockfile = true
  }
}

provider "kubernetes" {
  config_path = "~/.kube/config"
}

data "kubernetes_secret_v1" "garage_admin_token" {
  metadata {
    name      = "garage-admin-token"
    namespace = local.garage_namespace
  }
}

provider "garage" {
  endpoint = var.admin_endpoint
  token    = data.kubernetes_secret_v1.garage_admin_token.data.token
}
