terraform {
  required_version = ">= 1.6.0"

  backend "s3" {
    bucket         = "ecommerce-devsecops-tfstate-ap-south-1"
    key            = "iam/terraform.tfstate"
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

data "terraform_remote_state" "eks" {
  backend = "s3"
  config = {
    bucket = "ecommerce-devsecops-tfstate-ap-south-1"
    key    = "eks/terraform.tfstate"
    region = "ap-south-1"
  }
}

module "iam_irsa" {
  source            = "../modules/iam-irsa"
  cluster_name      = data.terraform_remote_state.eks.outputs.cluster_name
  oidc_provider_arn = data.terraform_remote_state.eks.outputs.oidc_provider_arn
  oidc_provider_url = data.terraform_remote_state.eks.outputs.oidc_provider_url
  db_secret_arn     = data.terraform_remote_state.network.outputs.db_secret_arn
  kms_key_arn       = data.terraform_remote_state.network.outputs.kms_key_arn
}

output "alb_controller_role_arn" { value = module.iam_irsa.alb_controller_role_arn }
output "eso_role_arn" { value = module.iam_irsa.eso_role_arn }
output "karpenter_controller_role_arn" { value = module.iam_irsa.karpenter_controller_role_arn }
output "karpenter_interruption_queue_name" { value = module.iam_irsa.karpenter_interruption_queue_name }
