terraform {
  required_version = ">= 1.6.0"

  backend "s3" {
    bucket         = "ecommerce-devsecops-tfstate-ap-south-1"
    key            = "ecr/terraform.tfstate"
    region         = "ap-south-1"
    dynamodb_table = "ecommerce-devsecops-tflock"
    encrypt        = true
  }

  required_providers {
    aws = { source = "hashicorp/aws", version = "~> 5.70" }
  }
}

provider "aws" {
  region = var.aws_region
}

variable "aws_region" {
  type    = string
  default = "ap-south-1"
}

data "terraform_remote_state" "network" {
  backend = "s3"
  config = {
    bucket = "ecommerce-devsecops-tfstate-ap-south-1"
    key    = "network/terraform.tfstate"
    region = "ap-south-1"
  }
}

module "ecr" {
  source      = "../modules/ecr"
  kms_key_arn = data.terraform_remote_state.network.outputs.kms_key_arn
}

output "repository_urls" {
  value = module.ecr.repository_urls
}
