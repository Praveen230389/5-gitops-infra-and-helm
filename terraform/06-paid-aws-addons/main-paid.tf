# ==============================================================================
# LAYER 06: ISOLATED PAID AWS ADD-ONS (NAT Gateway, RDS, Redis, CloudWatch, GuardDuty)
# ==============================================================================
# Run `terraform apply` here when actively testing full-stack stateful workloads.
# Run `terraform destroy` ONLY inside `06-paid-aws-addons/` to pause hourly
# AWS charges without touching your VPC, IAM, or EKS Cluster!

terraform {
  required_version = ">= 1.6.0"

  backend "s3" {
    bucket         = "praveen-ecommerce-tfstate-mumbai-01"
    key            = "paid-addons/terraform.tfstate"
    region         = "ap-south-1"
    dynamodb_table = "ecommerce-devsecops-tflock"
    encrypt        = true
  }

  required_providers {
    aws    = { source = "hashicorp/aws", version = "~> 5.70" }
    random = { source = "hashicorp/random", version = "~> 3.6" }
  }
}

provider "aws" {
  region = var.aws_region
}

variable "aws_region" {
  type    = string
  default = "ap-south-1"
}

variable "enable_rds" {
  type    = bool
  default = true
}

variable "enable_redis" {
  type    = bool
  default = true
}

variable "enable_guardduty" {
  type    = bool
  default = true
}

data "terraform_remote_state" "network" {
  backend = "s3"
  config = {
    bucket = "praveen-ecommerce-tfstate-mumbai-01"
    key    = "network/terraform.tfstate"
    region = "ap-south-1"
  }
}

data "terraform_remote_state" "eks" {
  backend = "s3"
  config = {
    bucket = "praveen-ecommerce-tfstate-mumbai-01"
    key    = "eks/terraform.tfstate"
    region = "ap-south-1"
  }
}

module "paid_addons" {
  source                 = "../modules/paid-addons"
  cluster_name           = try(data.terraform_remote_state.eks.outputs.cluster_name, "ecommerce-prod-eks")
  vpc_id                 = data.terraform_remote_state.network.outputs.vpc_id
  vpc_cidr               = data.terraform_remote_state.network.outputs.vpc_cidr
  public_subnet_id       = data.terraform_remote_state.network.outputs.public_subnet_ids[0]
  private_subnet_ids     = data.terraform_remote_state.network.outputs.private_subnet_ids
  private_route_table_id = data.terraform_remote_state.network.outputs.private_route_table_id
  kms_key_arn            = data.terraform_remote_state.network.outputs.kms_key_arn
  enable_rds             = var.enable_rds
  enable_redis           = var.enable_redis
  enable_guardduty       = var.enable_guardduty
}

output "nat_gateway_id" { value = module.paid_addons.nat_gateway_id }
output "rds_endpoint" { value = module.paid_addons.rds_endpoint }
output "redis_endpoint" { value = module.paid_addons.redis_endpoint }
output "cloudwatch_log_group_name" { value = module.paid_addons.cloudwatch_log_group_name }
