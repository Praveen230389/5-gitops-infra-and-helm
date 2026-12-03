terraform {
  required_version = ">= 1.6.0"

  backend "s3" {
    bucket         = "ecommerce-devsecops-tfstate-ap-south-1"
    key            = "network/terraform.tfstate"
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

variable "cluster_name" {
  type    = string
  default = "ecommerce-prod-eks"
}

module "vpc" {
  source       = "../modules/vpc"
  cluster_name = var.cluster_name
}

output "vpc_id" { value = module.vpc.vpc_id }
output "vpc_cidr" { value = module.vpc.vpc_cidr }
output "public_subnet_ids" { value = module.vpc.public_subnet_ids }
output "private_subnet_ids" { value = module.vpc.private_subnet_ids }
output "private_route_table_id" { value = module.vpc.private_route_table_id }
output "private_nodes_sg_id" { value = module.vpc.private_nodes_sg_id }
output "kms_key_arn" { value = module.vpc.kms_key_arn }
output "db_secret_arn" { value = module.vpc.db_secret_arn }
