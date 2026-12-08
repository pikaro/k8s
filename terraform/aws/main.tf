terraform {
  required_version = "~> 1.12.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.75.0"
    }

    random = {
      source  = "hashicorp/random"
      version = "~> 3.7.0"
    }
  }

  backend "s3" {
    bucket       = local.terraform_state_bucket_name
    key          = "k8s/terraform.tfstate"
    region       = "eu-central-1"
    use_lockfile = true
  }
}

provider "aws" {
  region = "eu-central-1"
}

# CloudFront only accepts ACM certificates from us-east-1
provider "aws" {
  alias  = "us_east_1"
  region = "us-east-1"
}
